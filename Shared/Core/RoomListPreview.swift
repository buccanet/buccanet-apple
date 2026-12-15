import Foundation

/// The line under a room's name in the list: Locked for a locked room, the draft the person left
/// there, else the newest message with who wrote it, else how many members the room has, or for
/// a direct chat that nothing was written yet.
struct RoomListPreview: Equatable {
    /// "Draft:", "You:" or the author's first name, set apart from the text.
    let lead: String?
    let text: String
    /// True for a draft, which never reads as a message already sent.
    let draft: Bool

    /// `voiceDraft` is the length of a voice message the person recorded there and left unsent.
    static func of(_ room: RoomInfo, voiceDraft: Duration? = nil, me: String? = nil) -> RoomListPreview {
        // A locked room shows nothing of what it holds until it is opened.
        if room.locked { return RoomListPreview(lead: nil, text: String(localized: "Locked"), draft: false) }
        if let draft = room.draft, !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return RoomListPreview(lead: String(localized: "Draft:"), text: oneLine(draft), draft: true)
        }
        if let voiceDraft {
            let length = MediaFormat.duration(voiceDraft.timeInterval)
            return RoomListPreview(lead: String(localized: "Draft:"), text: String(localized: "Voice message \(length)"), draft: true)
        }
        guard let last = room.lastMessage else { return RoomListPreview(lead: nil, text: empty(room), draft: false) }
        // What happened to the room reads as its sentence, with no author.
        if let event = last.system { return RoomListPreview(lead: nil, text: SystemLine.sentence(event, me: me), draft: false) }
        let text = last.deleted ? String(localized: "This message was deleted") : oneLine(MediaWording.line(last))
        return RoomListPreview(lead: lead(last, direct: room.peer != nil), text: text, draft: false)
    }

    /// "You:" for the person's own message from any of its devices; the author's first name in a
    /// group; nothing in a direct chat, where the name above says who wrote.
    private static func lead(_ message: ChatMessage, direct: Bool) -> String? {
        if message.own { return String(localized: "You:") }
        if direct { return nil }
        let first = message.authorName.split(whereSeparator: \.isWhitespace).first.map(String.init) ?? message.authorName
        return String(localized: "\(first):")
    }

    /// A room with no message yet says how many it holds; a direct chat holds two people, and says
    /// that nothing was written yet.
    private static func empty(_ room: RoomInfo) -> String {
        if room.peer != nil { return String(localized: "No messages yet") }
        let count = room.members.count
        return count == 1 ? String(localized: "1 member") : String(localized: "\(count) members")
    }

    /// The most characters a preview keeps, so a long text never reaches the row or VoiceOver whole.
    static let previewLength = 100

    /// The first line that holds text, cut on a whole character with an ellipsis past 100.
    static func oneLine(_ text: String) -> String {
        let first = text.split(whereSeparator: \.isNewline).first { !$0.allSatisfy(\.isWhitespace) } ?? ""
        guard first.count > previewLength else { return String(first) }
        return first.prefix(previewLength).trimmingCharacters(in: .whitespaces) + "…"
    }
}
