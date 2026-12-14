import UserNotifications
import XCTest
@testable import BuccanetMac

/// What the Mac's notifications hold and what their Reply does. Notification Center itself cannot
/// be driven by a test: banners and their reply field belong to the system, so the content and
/// the reply handler are checked directly, the handler against the live relay.
@MainActor
final class NotificationTests: XCTestCase {
    func testARoomsNotificationHoldsItsTitleAndLatestLinesUnderTheRoomsId() {
        let content = Alerts.messageContent(["Eve: Lunch?", "Eve: At noon"], title: "Crew", roomId: "r1", locked: false)
        XCTAssertEqual(content.title, "Crew")
        XCTAssertEqual(content.body, "Eve: Lunch?\nEve: At noon")
        XCTAssertEqual(content.threadIdentifier, "r1")
        XCTAssertEqual(content.userInfo["roomId"] as? String, "r1")
        XCTAssertEqual(content.categoryIdentifier, Alerts.messageCategory, "Reply is offered")
    }

    func testALockedRoomsNotificationShowsNothingOfIt() {
        let content = Alerts.messageContent(["Eve: Lunch?"], title: "Crew", roomId: "r1", locked: true)
        XCTAssertEqual(content.title, "")
        XCTAssertEqual(content.body, "New message")
        XCTAssertEqual(content.categoryIdentifier, Alerts.lockedCategory, "no Reply for a locked room")
    }

    /// The handler a notification's Reply calls queues the text and waits for the relay to take it.
    func testAReplyFromANotificationIsSent() async throws {
        let session = Session()
        try await session.createDevice(name: "Notification Tester")
        let form = GroupForm()
        form.title = "Notified room"
        form.maxMembers = 8
        let created = try await session.createGroup(form.draft)
        let room = try XCTUnwrap(created)
        await session.replyFromNotification("Answered from the banner", roomId: room.roomId)
        XCTAssertEqual(session.rooms.first { $0.roomId == room.roomId }?.lastMessage?.text, "Answered from the banner")
        // The handler returned once the relay answered; the list reads the sent state as the core reports it.
        for _ in 0 ..< 100 where session.rooms.first(where: { $0.roomId == room.roomId })?.lastMessage?.delivery != .sent {
            try await Task.sleep(for: .milliseconds(100))
            await session.refreshRooms()
        }
        XCTAssertEqual(session.rooms.first { $0.roomId == room.roomId }?.lastMessage?.delivery, .sent, "the relay did not take the reply")
        try await session.deleteThisDevice()
    }
}
