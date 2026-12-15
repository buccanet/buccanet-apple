import XCTest
@testable import BuccanetMac

/// Undo after Delete for me brings the message back in the conversation.
@MainActor
final class UndoDeleteTests: XCTestCase {
    func testUndoBringsAMessageDeletedForMeBack() async throws {
        let session = Session()
        try await session.createDevice(name: "Undo Tester")
        let form = GroupForm()
        form.title = "Undo room"
        form.maxMembers = 8
        let created = try await session.createGroup(form.draft)
        let room = try XCTUnwrap(created)
        _ = await session.send("Keep me", to: room.roomId)
        // Delete for me acts on a message the relay ordered.
        for _ in 0 ..< 100 where session.rooms.first(where: { $0.roomId == room.roomId })?.lastMessage?.delivery != .sent {
            try await Task.sleep(for: .milliseconds(100))
            await session.refreshRooms()
        }
        let opened = await session.openTimeline(room)
        let timeline = try XCTUnwrap(opened)
        let message = try XCTUnwrap(timeline.messages.last { $0.text == "Keep me" })
        await session.deleteForMe([message])
        XCTAssertFalse(timeline.messages.contains { $0.id == message.id }, "the message stayed")
        await session.undoDeleteForMe([message])
        XCTAssertTrue(timeline.messages.contains { $0.id == message.id }, "Undo did not bring the message back; notice: \(session.notice ?? "none")")
        try await session.deleteThisDevice()
    }

    func testAMessageReadAgainBelongsOnceTheStretchReachesTheFirstMessage() {
        XCTAssertTrue(Timeline.holds(7, oldest: 5, moreBefore: true))
        XCTAssertFalse(Timeline.holds(3, oldest: 5, moreBefore: true), "older than the stretch, with more before it")
        XCTAssertTrue(Timeline.holds(3, oldest: 5, moreBefore: false), "the oldest message brought back by Undo")
        XCTAssertTrue(Timeline.holds(3, oldest: nil, moreBefore: false))
    }
}
