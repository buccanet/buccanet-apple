import Foundation

/// The line under a room's name in the list: Locked for a locked room, the draft the person left
/// there, else the newest message with who wrote it, else how many members the room has.
struct RoomPreview: Equatable {
    /// "Draft:", "You:" or the author's first name, set apart from the text.
    let lead: String?
    let text: String
    /// True for a draft, which never reads as a message already sent.
    let draft: Bool

    static func of(_ room: RoomInfo) -> RoomPreview {
        // A locked room shows nothing of what it holds until it is opened.
        if room.locked { return RoomPreview(lead: nil, text: String(localized: "Locked"), draft: false) }
        if let draft = room.draft, !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return RoomPreview(lead: String(localized: "Draft:"), text: oneLine(draft), draft: true)
        }
        guard let last = room.lastMessage else {
            let count = room.members.count
            return RoomPreview(lead: nil, text: String(localized: "\(count) members"), draft: false)
        }
        return RoomPreview(lead: lead(last, direct: room.peer != nil), text: oneLine(MediaWording.line(last)), draft: false)
    }

    /// "You:" for the person's own message from any of its devices; the author's first name in a
    /// group; nothing in a direct chat, where the name above says who wrote.
    private static func lead(_ message: ChatMessage, direct: Bool) -> String? {
        if message.own { return String(localized: "You:") }
        if direct { return nil }
        let first = message.authorName.split(whereSeparator: \.isWhitespace).first.map(String.init) ?? message.authorName
        return String(localized: "\(first):")
    }

    /// Line breaks read as spaces in a one or two line preview.
    private static func oneLine(_ text: String) -> String {
        text.split(whereSeparator: \.isNewline).joined(separator: " ")
    }
}
