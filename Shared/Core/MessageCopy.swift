import Foundation

/// What Copy puts on the clipboard: one message's text as written, or several oldest first, each
/// under its author and time, with no ids or other inner data.
enum MessageCopy {
    static func text(of messages: [ChatMessage]) -> String {
        let ordered = messages.sorted(by: chronological)
        guard ordered.count > 1 else { return ordered.first.map(body) ?? "" }
        return ordered.map { message in
            let time = MessageTime.date(message.at).map { $0.formatted(date: .abbreviated, time: .shortened) } ?? ""
            return "[\(time)] \(message.authorName): \(body(message))"
        }.joined(separator: "\n")
    }

    /// Older first: by seq once the relay ordered both, the outbox after every stored message.
    static func chronological(_ a: ChatMessage, _ b: ChatMessage) -> Bool {
        switch (a.seq, b.seq) {
        case (0, 0): a.at < b.at
        case (0, _): false
        case (_, 0): true
        default: a.seq < b.seq
        }
    }

    /// A message's text; a photo or a file without a caption reads as its name.
    private static func body(_ message: ChatMessage) -> String {
        if !message.text.isEmpty { return message.text }
        return message.attachments.compactMap(\.name).joined(separator: ", ")
    }
}
