import XCTest
@testable import BuccanetMac

/// The rules behind Add a friend, Add people and agent steps, without the relay.
@MainActor
final class FriendsTests: XCTestCase {
    func testFriendTargetTellsLinksFromNames() {
        XCTAssertEqual(FriendTarget("  @funnyMonkey \n"), .name("@funnyMonkey"))
        XCTAssertEqual(FriendTarget("https://app.buccanet.com/contact#abc"), .link("https://app.buccanet.com/contact#abc"))
        XCTAssertNil(FriendTarget("   "))
    }

    func testTimeLeftCountsDownToNil() throws {
        let expiry = try XCTUnwrap(FriendNames.expiry("2026-12-04T10:10:00.250Z"))
        XCTAssertEqual(FriendNames.timeLeft(until: expiry, now: expiry.addingTimeInterval(-581.5)), "9:41")
        XCTAssertNil(FriendNames.timeLeft(until: expiry, now: expiry))
        XCTAssertNotNil(FriendNames.expiry("2026-12-04T10:10:00Z"))
    }

    func testPickingMatchesAnyCaseAndWordsTheNotice() {
        let ivy = Contact(personId: "p1", name: "Ivy Chen", kind: .human, devices: ["d1"], blocked: false, photo: nil, invitable: true)
        let jo = Contact(personId: "p2", name: "Jo", kind: .agent, devices: ["d2"], blocked: false, photo: nil, invitable: true)
        XCTAssertEqual(PeoplePicking.matching([ivy, jo], " chen ").map(\.personId), ["p1"])
        XCTAssertEqual(PeoplePicking.matching([ivy, jo], "").count, 2)
        XCTAssertEqual(PeoplePicking.sentNotice(["Ivy"], room: "Crew"), "Invitation sent to Ivy. Ivy joins Crew after accepting.")
        // The names join as the locale lists them.
        let listed = ["Ivy", "Jo", "Al"].formatted(.list(type: .and))
        XCTAssertEqual(PeoplePicking.sentNotice(["Ivy", "Jo", "Al"], room: "Crew"), "Invitations sent to \(listed). Each joins Crew after accepting.")
    }

    func testAgentStepReadsInBothPresets() {
        let face = Face(id: "agent-a", name: "Claude", kind: .agent)
        let drafting = LiveMember(face: face, working: true, step: "Drafting release notes.")
        XCTAssertEqual(drafting.status, "Claude · Drafting release notes.")
        XCTAssertEqual(drafting.command, "drafting release notes…")
        XCTAssertEqual(LiveMember(face: face, working: true).command, "working on it…")
        XCTAssertEqual(LiveMember(face: face, working: false).status, "Claude is typing…")
        XCTAssertEqual(LiveMember(face: face, working: false, recording: true).status, "Claude is recording a voice message…", "recording reads apart from typing")
    }

    /// The code reads the right way up: finder patterns at three corners, none at the bottom right.
    func testQRCodeHasItsFindersInPlace() throws {
        let matrix = try XCTUnwrap(QRMatrix.encode("https://app.buccanet.com/contact#" + String(repeating: "x", count: 1200)))
        func finder(_ x: Int, _ y: Int) -> Bool {
            (0..<7).allSatisfy { matrix[x + $0, y] && matrix[x + $0, y + 6] && matrix[x, y + $0] && matrix[x + 6, y + $0] }
        }
        let end = matrix.size - 7
        XCTAssertEqual([finder(0, 0), finder(end, 0), finder(0, end), finder(end, end)], [true, true, true, false])
    }
}
