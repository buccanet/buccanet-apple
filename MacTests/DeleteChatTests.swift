import XCTest
@testable import BuccanetMac

/// Delete chat on a direct chat the other person never joined: it leaves the list.
@MainActor
final class DeleteChatTests: XCTestCase {
    func testDeletingAChatThePeerNeverJoinedRemovesIt() async throws {
        let sam = Session()
        try await sam.createDevice(name: "Sam Delete")
        let bob = try await BuccanetClient.register(relayUrl: sam.relayURL, name: "Bob Delete", kind: .human, host: SilentPeer())
        let samClient = try XCTUnwrap(sam.client)
        let contacts = try await samClient.addContactLink(link: try await bob.contactLink())
        let person = try XCTUnwrap(contacts.first?.personId)
        try await sam.openDirect(person)
        let roomId = try XCTUnwrap(sam.selectedRoom)
        XCTAssertTrue(sam.rooms.contains { $0.roomId == roomId })
        do {
            try await sam.leaveRoom(roomId)
        } catch {
            XCTFail("Delete chat was refused: \(error)")
        }
        XCTAssertFalse(sam.rooms.contains { $0.roomId == roomId }, "the chat stayed in the list")
        try await sam.deleteThisDevice()
    }
}

private final class SilentPeer: BuccanetHost, @unchecked Sendable {
    func onEvent(event: ClientEvent) {}
    func saveState(state: Data) {}
}
