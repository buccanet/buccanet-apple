import Foundation

extension RoomInfo {
    /// The name the app shows, as the SDK names a room: its title, or for a direct chat the
    /// other person's name, from the card when the person has not joined yet or has left.
    var name: String? {
        if let title { return title }
        guard let peer else { return nil }
        return members.first { $0.personId == peer }?.name ?? peerName
    }
}
