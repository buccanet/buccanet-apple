import XCTest
@testable import BuccanetMac

/// Who receives the person's photo, against the live relay, through the session calls the
/// Privacy pickers and Profile make: with My contacts the photo reaches a room of contacts and no
/// room holding a stranger, and with Nobody the members drop the copy they had. The system's
/// photo picker takes no scripted tap, so the photo comes in through `setPhoto` as the picker
/// hands it over.
@MainActor
final class PrivacyTests: XCTestCase {
    private var sam: Session!
    private var bob: BuccanetClient!
    private var claire: BuccanetClient!

    func testThePhotoReachesContactsOnlyAndNobodyTakesItBack() async throws {
        sam = Session()
        try await sam.createDevice(name: "Sam Privacy")
        bob = try await BuccanetClient.register(relayUrl: sam.relayURL, name: "Bob Privacy", kind: .human, host: SilentHost())
        claire = try await BuccanetClient.register(relayUrl: sam.relayURL, name: "Claire Privacy", kind: .human, host: SilentHost())
        let samClient = try XCTUnwrap(sam.client)
        _ = try await samClient.addContactLink(link: try await bob.contactLink())
        _ = try await bob.addContactLink(link: try await samClient.contactLink())
        let pair = try await room("Pair", joiners: [bob])
        let trio = try await room("Trio", joiners: [bob, claire])

        let read = await sam.privacy()
        var privacy = try XCTUnwrap(read)
        privacy.photo = .contacts
        await sam.setPrivacy(privacy)
        try await sam.setPhoto(Self.jpeg)
        let bobSees = try await photo(seenBy: bob, in: pair, becomes: true)
        XCTAssertTrue(bobSees, "Bob, a contact, never received the photo")
        let claireSees = try await photo(seenBy: claire, in: trio, becomes: true, within: 5)
        XCTAssertFalse(claireSees, "Claire, no contact of Sam, received the photo")

        privacy.photo = .nobody
        await sam.setPrivacy(privacy)
        let bobKeeps = try await photo(seenBy: bob, in: pair, becomes: false)
        XCTAssertFalse(bobKeeps, "Bob kept the photo after Nobody")
        try await sam.deleteThisDevice()
    }

    /// A room of Sam's that each joiner enters through its invite link, Sam letting each in.
    private func room(_ title: String, joiners: [BuccanetClient]) async throws -> String {
        let form = GroupForm()
        form.title = title
        form.maxMembers = 8
        let created = try await sam.createGroup(form.draft)
        let roomId = try XCTUnwrap(created).roomId
        let link = try await sam.invite(roomId)
        let samClient = try XCTUnwrap(sam.client)
        for joiner in joiners {
            let asked = try await joiner.join(link: link)
            try await samClient.approve(roomId: roomId, requestId: asked.requestId)
            for _ in 0 ..< 100 where await !joiner.rooms().contains(where: { $0.roomId == roomId }) {
                try? await joiner.sync()
                try await Task.sleep(for: .milliseconds(200))
            }
        }
        return roomId
    }

    /// Whether the member's view of Sam in the room shows a photo once it settles as expected.
    private func photo(seenBy member: BuccanetClient, in roomId: String, becomes shown: Bool, within seconds: Int = 30) async throws -> Bool {
        let samDevice = try XCTUnwrap(sam.me?.deviceId)
        var current = false
        for _ in 0 ..< seconds * 5 {
            try? await member.sync()
            let room = await member.rooms().first { $0.roomId == roomId }
            current = room?.members.first { $0.deviceId == samDevice }?.photo != nil
            if current == shown { break }
            try await Task.sleep(for: .milliseconds(200))
        }
        return current
    }

    /// A small square photo, as Profile makes one from the picked image.
    private static var jpeg: Data {
        let image = NSImage(size: NSSize(width: 64, height: 64), flipped: false) { rect in
            NSColor.systemTeal.setFill()
            rect.fill()
            return true
        }
        let tiff = image.tiffRepresentation ?? Data()
        return NSBitmapImageRep(data: tiff)?.representation(using: .jpeg, properties: [:]) ?? Data()
    }
}

/// A member device that keeps nothing: the test reads its calls, not its events.
private final class SilentHost: BuccanetHost, @unchecked Sendable {
    func onEvent(event: ClientEvent) {}
    func saveState(state: Data) {}
}
