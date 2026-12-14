import Foundation

/// The words that differ between a direct chat, which holds two people, and a room: the chat's
/// details are the other person's contact info, and the person deletes a chat where it leaves a room.
enum ChatWording {
    static func details(_ room: RoomInfo) -> LocalizedStringResource {
        room.peer == nil ? "Room details" : "Contact info"
    }

    static func search(_ room: RoomInfo) -> String {
        room.peer == nil ? String(localized: "Search in this room") : String(localized: "Search in this chat")
    }

    static func lock(_ room: RoomInfo) -> String {
        room.peer == nil ? String(localized: "Lock this room") : String(localized: "Lock this chat")
    }

    static func removeLock(_ room: RoomInfo) -> String {
        room.peer == nil ? String(localized: "Remove the lock of this room") : String(localized: "Remove the lock of this chat")
    }

    static func leave(_ room: RoomInfo) -> String {
        room.peer == nil ? String(localized: "Leave room") : String(localized: "Delete chat")
    }

    static func leaveQuestion(_ room: RoomInfo) -> String {
        room.peer == nil ? String(localized: "Leave this room?") : String(localized: "Delete this chat?")
    }

    static func leaveConfirm(_ room: RoomInfo) -> String {
        room.peer == nil ? String(localized: "Leave") : String(localized: "Delete")
    }

    static func leaveExplained(_ room: RoomInfo) -> String {
        guard room.peer != nil else {
            if alone(in: room) { return String(localized: "You're the only member. Leaving deletes this room.") }
            return String(localized: "You stop receiving its messages and can no longer write in it. This device deletes the room's keys, and the room leaves your list. Others keep what was said.")
        }
        let name = room.name ?? String(localized: "The other person")
        return String(localized: "This device deletes the chat and its messages, and the chat leaves your list. \(name) keeps their copy.")
    }

    /// Every member is one of the person's own devices: leaving closes the room for good.
    static func alone(in room: RoomInfo) -> Bool {
        guard let person = room.members.first?.personId else { return room.members.count <= 1 }
        return room.members.allSatisfy { $0.personId == person }
    }
}
