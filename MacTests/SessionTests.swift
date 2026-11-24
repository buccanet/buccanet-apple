import XCTest
@testable import BuccanetMac

/// Runs the Mac app's session against the live relay without touching the screen:
/// a device is created, persisted in the Keychain, restored, and exchanges messages.
@MainActor
final class SessionTests: XCTestCase {
    func testDeviceRoomAndMessageRoundTrip() async throws {
        let session = Session()
        try await session.createDevice(name: "Mac Tester")
        XCTAssertEqual(session.status, .ready)
        let created = try await session.createRoom(title: "Mac room", approval: true, maxMembers: 8)
        let room = try XCTUnwrap(created)
        try await session.send("Hello from the Mac", to: room.roomId)
        XCTAssertEqual(session.messages[room.roomId]?.last?.text, "Hello from the Mac")

        let restored = Session()
        await restored.boot()
        XCTAssertEqual(restored.status, .ready)
        XCTAssertEqual(restored.me?.deviceId, session.me?.deviceId)
        XCTAssertTrue(restored.rooms.contains { $0.roomId == room.roomId })
        XCTAssertEqual(restored.messages[room.roomId]?.last?.text, "Hello from the Mac")
    }
}
