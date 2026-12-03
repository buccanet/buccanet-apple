import Foundation
import os

/// What the members of a room are doing, and how far this device read each room.
extension Session {
    /// A member's newest activity replaces the one it had in its room.
    func record(_ update: Activity, in roomId: String) {
        var list = activity[roomId] ?? []
        list.removeAll { $0.deviceId == update.deviceId }
        list.append(update)
        activity[roomId] = list
    }

    /// Marks the room read up to its newest message while it is on screen; a failure only costs the unread count.
    func markRead(_ roomId: String) async {
        guard let client, let room = rooms.first(where: { $0.roomId == roomId }),
              let newest = messages[roomId]?.last?.seq else { return }
        if room.unread == 0 && room.readSeq >= newest { return }
        do {
            let read = try await client.markRead(roomId: roomId, seq: newest)
            if let index = rooms.firstIndex(where: { $0.roomId == roomId }) { rooms[index] = read }
        } catch {
            Logger(subsystem: "chat.buccanet", category: "read").warning("marking read failed: \(error.localizedDescription)")
        }
    }

    /// The devices of the person using this device in a room: this one and the others of the same person.
    func myDevices(in room: RoomInfo) -> Set<String> {
        guard let me = me?.deviceId else { return [] }
        let person = room.members.first { $0.deviceId == me }?.personId
        let others = room.members.filter { person != nil && $0.personId == person }.map(\.deviceId)
        return Set(others).union([me])
    }
}
