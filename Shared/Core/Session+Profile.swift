import Foundation

/// This device's profile photo, and the faces the screens draw from the core's records.
extension Session {
    func refreshMyPhoto() async {
        guard let client else { return }
        myPhoto = await client.ownPhoto()
    }

    /// Sets an image already sized by `ProfilePhoto`; the core sends it to every room.
    func setPhoto(_ jpeg: Data) async throws {
        guard let client else { return }
        myPhoto = try await client.setPhoto(bytes: jpeg)
    }

    func removePhoto() async throws {
        guard let client else { return }
        try await client.removePhoto()
        myPhoto = nil
    }

    /// The face of this device: its name and its photo.
    var myFace: Face? {
        guard let me else { return nil }
        return Face(id: me.deviceId, name: me.name, kind: .human, photo: myPhoto)
    }

    /// The face of a message's author, with the photo its member record carries.
    func face(of message: ChatMessage, in room: RoomInfo) -> Face {
        let member = room.members.first { $0.deviceId == message.senderDeviceId }
        return Face(id: message.senderDeviceId, name: message.authorName, kind: message.authorKind, photo: member?.photo)
    }

    /// Puts a join card away in its room for this launch; the request stays in People and the list.
    func hideJoinCard(_ request: PendingJoin) {
        hiddenJoinCards.insert(request.requestId)
    }
}
