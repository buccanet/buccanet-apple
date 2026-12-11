import Foundation

/// The chips over the room list: every room, the rooms with something to read, the groups, or one
/// of the person's lists. A filter only picks among the rooms the device already holds, so
/// switching reads nothing from the network. Archived rooms stay out of every filter; the archive
/// shows them.
enum RoomFilter: Hashable {
    case all
    case unread
    case groups
    case list(String)

    func includes(_ room: RoomInfo) -> Bool {
        switch self {
        case .all: true
        case .unread: room.unread > 0 || room.markedUnread
        case .groups: room.peer == nil
        case let .list(id): room.lists.contains(id)
        }
    }

    /// The rooms of the main list under this filter, in the core's order: pinned first, then the
    /// most recently active.
    func rooms(_ rooms: [RoomInfo]) -> [RoomInfo] {
        rooms.filter { !$0.archived && includes($0) }
    }

    /// A filter on a list that no longer exists falls back to every room.
    func valid(in lists: [ChatList]) -> RoomFilter {
        if case let .list(id) = self, !lists.contains(where: { $0.id == id }) { return .all }
        return self
    }
}

/// How often a room notifies, in the order the menus offer them.
enum NotificationLevels {
    static let all: [NotificationLevel] = [.every, .mentions, .tenMinutes, .hourly, .off]

    static func label(_ level: NotificationLevel) -> String {
        switch level {
        case .every: String(localized: "Every message")
        case .mentions: String(localized: "Mentions and replies only")
        case .tenMinutes: String(localized: "At most one every 10 minutes")
        case .hourly: String(localized: "At most one an hour")
        case .off: String(localized: "Off")
        }
    }

    /// The symbol a muted room shows in the list; none for a room that notifies every message.
    static func symbol(_ level: NotificationLevel) -> String? {
        switch level {
        case .every: nil
        case .mentions: "at"
        case .tenMinutes, .hourly: "bell.badge.clock"
        case .off: "bell.slash"
        }
    }
}
