import Foundation

/// What the members of a room are doing.
extension Session {
    /// A member's newest activity replaces the one it had in its room.
    func record(_ update: Activity, in roomId: String) {
        var list = activity[roomId] ?? []
        list.removeAll { $0.deviceId == update.deviceId }
        list.append(update)
        activity[roomId] = list
    }

    /// The devices of the person using this device in a room: this one and the others of the
    /// same person, as the core marks them.
    func myDevices(in room: RoomInfo) -> Set<String> {
        Set(room.members.filter(\.own).map(\.deviceId))
    }
}

/// What this device shares with the rooms: typing, read positions and presence. Each is
/// reciprocal, as in Signal: a person who keeps its read positions sees no one else's.
extension Session {
    func privacy() async -> Privacy? {
        await client?.privacy()
    }

    func setPrivacy(_ privacy: Privacy) async {
        await client?.setPrivacy(privacy: privacy)
    }
}
