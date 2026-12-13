import XCTest
@testable import BuccanetMac

/// Runs the Mac app's session against the live relay without touching the screen:
/// a device is created, persisted in the Keychain, restored, and exchanges messages.
@MainActor
final class SessionTests: XCTestCase {
    /// A group of up to eight members that asks an admin before each join, made in one call.
    private func draft(_ title: String) -> GroupDraft {
        let form = GroupForm()
        form.title = title
        form.maxMembers = 8
        return form.draft
    }

    func testDeviceRoomAndMessageRoundTrip() async throws {
        let session = Session()
        try await session.createDevice(name: "Mac Tester")
        XCTAssertEqual(session.status, .ready)
        let created = try await session.createGroup(draft("Mac room"))
        let room = try XCTUnwrap(created)
        let queued = await session.send("Hello from the Mac", to: room.roomId)
        XCTAssertTrue(queued)
        // The outbox shows the text at once; the open stream sends it and the core marks it sent.
        XCTAssertEqual(lastMessage(session, room.roomId)?.text, "Hello from the Mac")
        try await waitUntil { lastMessage(session, room.roomId)?.delivery == .sent }

        let restored = Session()
        await restored.boot()
        XCTAssertEqual(restored.status, .ready)
        XCTAssertEqual(restored.me?.deviceId, session.me?.deviceId)
        XCTAssertTrue(restored.rooms.contains { $0.roomId == room.roomId })
        XCTAssertEqual(lastMessage(restored, room.roomId)?.text, "Hello from the Mac")
    }

    /// The budgets of spec 293, measured on this Mac against the live relay: a sent text shows in
    /// under 100 ms and a conversation the device holds opens in under 250 ms.
    func testASentTextShowsAndAHeldConversationOpensWithinBudget() async throws {
        let session = Session()
        try await session.createDevice(name: "Budget Tester")
        let created = try await session.createGroup(draft("Budget room"))
        let room = try XCTUnwrap(created)
        _ = await session.openTimeline(room)
        let clock = ContinuousClock()
        var sends: [Duration] = []
        for index in 1...30 {
            let start = clock.now
            _ = await session.send("Budget line \(index)", to: room.roomId)
            sends.append(clock.now - start)
        }
        let held = try XCTUnwrap(session.rooms.first { $0.roomId == room.roomId })
        let start = clock.now
        _ = await session.openTimeline(held)
        let open = clock.now - start
        let slowest = try XCTUnwrap(sends.max())
        print("BUDGET send slowest \(slowest), median \(sends.sorted()[sends.count / 2]); open \(open)")
        XCTAssertLessThan(slowest, .milliseconds(100), "a sent text took too long to show")
        XCTAssertLessThan(open, .milliseconds(250), "the conversation took too long to open")
        // The device goes, so its saves no longer reach the Keychain the next test reads.
        try await session.deleteThisDevice()
    }

    /// A request decided outside the session leaves its list through the core's joinClosed, and a
    /// member that asks again reads that it is in.
    func testJoinRequestClosesAndAMemberAsksNothing() async throws {
        let admin = Session()
        try await admin.createDevice(name: "Mac Admin")
        let created = try await admin.createGroup(draft("Mac door"))
        let room = try XCTUnwrap(created)
        let link = try await admin.invite(room.roomId)
        let joiner = try await BuccanetClient.register(relayUrl: admin.relayURL, name: "Mac Joiner", kind: .human, host: QuietHost())
        let asked = try await joiner.join(link: link)
        try await waitUntil { admin.pending.contains { $0.requestId == asked.requestId } }

        let client = try XCTUnwrap(admin.client)
        try await client.approve(roomId: room.roomId, requestId: asked.requestId)
        try await waitUntil { admin.pending.isEmpty }

        do {
            _ = try await joiner.join(link: link)
            XCTFail("a member asks nothing")
        } catch {
            XCTAssertEqual(ErrorWording.message(for: error), ErrorWording.alreadyMember)
        }
    }

    func testAnInvitePreviewNamesItsRoomAndAnExpiredLinkSaysSo() {
        let named = RoomPreview(roomId: "r", title: "Board", memberCount: 3, approval: true, expiresAt: "2026-12-20T10:00:00Z", joined: false)
        XCTAssertEqual(JoinWording.name(named), "Board")
        XCTAssertEqual(JoinWording.members(3), "3 members")
        XCTAssertEqual(JoinWording.members(1), "1 member")
        let unnamed = RoomPreview(roomId: "r", title: nil, memberCount: 1, approval: false, expiresAt: "", joined: true)
        XCTAssertEqual(JoinWording.name(unnamed), "A room", "an older link without a name still reads")
        XCTAssertEqual(String(localized: JoinWording.admission(unnamed)), "You're already in this room.")
        let expired = BuccanetError.Failed(reason: "gone", code: "invite_expired")
        XCTAssertEqual(ErrorWording.message(for: expired), ErrorWording.inviteExpired)
        let unknown = BuccanetError.Failed(reason: "no such invite", code: "not_found")
        XCTAssertEqual(JoinWording.failure(unknown), ErrorWording.inviteExpired, "a revoked link reads as one to replace")
    }

    func testAnAdminActionMadeTooSoonSaysTheRoleIsBeingSetUp() {
        let error = BuccanetError.Failed(reason: "admin key not confirmed", code: "admin_pending")
        XCTAssertEqual(ErrorWording.message(for: error), "Your admin role is being set up. Try again in a moment.")
    }

    private func lastMessage(_ session: Session, _ roomId: String) -> ChatMessage? {
        session.rooms.first { $0.roomId == roomId }?.lastMessage
    }

    /// Waits up to 30 seconds for `condition`, which the session's events make true.
    private func waitUntil(_ condition: () -> Bool) async throws {
        for _ in 0 ..< 300 where !condition() {
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertTrue(condition(), "the session reached the expected state within 30 seconds")
    }
}

/// A second device that keeps nothing: the test reads its calls, not its events.
private final class QuietHost: BuccanetHost, @unchecked Sendable {
    func onEvent(event: ClientEvent) {}
    func saveState(state: Data) {}
}
