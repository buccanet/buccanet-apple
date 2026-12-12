import Foundation

/// The messages a conversation holds, as pure data: the stored ones in log order, then the texts
/// still in the outbox in the order they were written. Every change keys by message id, since an
/// outbox message has no seq until the relay takes it.
struct TimelineEntries {
    private(set) var stored: [ChatMessage] = []
    private(set) var outbox: [ChatMessage] = []

    var all: [ChatMessage] { stored + outbox }

    /// The newest message the relay ordered, which reading and paging count from.
    var newestSeq: UInt64? { stored.last?.seq }
    var oldestSeq: UInt64? { stored.first?.seq }

    /// Puts older messages before the ones held, skipping any already there.
    mutating func prepend(_ page: [ChatMessage]) {
        let known = Set(stored.map(\.id))
        stored = page.filter { !known.contains($0.id) } + stored
    }

    mutating func setOutbox(_ messages: [ChatMessage]) {
        outbox = messages
    }

    /// A message the relay ordered, from another member or another device of the person: it takes
    /// its place by seq, once. True when it was new.
    @discardableResult
    /// Places a message by its id: the row with that id takes it, or it joins the log after every
    /// message at or before its seq. Several messages can share a seq, as the notes of one commit
    /// or a text and a note, so the seq only orders them. True when the message is new here.
    mutating func insert(_ message: ChatMessage) -> Bool {
        if let index = stored.firstIndex(where: { $0.id == message.id }) {
            stored[index] = message
            return false
        }
        let at = stored.firstIndex { $0.seq > message.seq } ?? stored.endIndex
        stored.insert(message, at: at)
        return true
    }

    /// A text of this device moved through the outbox: pending or failed, it replaces the outbox
    /// entry of its id or joins the outbox; sent, it leaves the outbox for its place in the log.
    mutating func apply(outgoing message: ChatMessage) {
        switch message.delivery {
        case .pending?, .failed?:
            // The relay may take a text before the call that queued it returns.
            if stored.contains(where: { $0.id == message.id }) { return }
            if let index = outbox.firstIndex(where: { $0.id == message.id }) {
                outbox[index] = message
            } else {
                outbox.append(message)
            }
        default:
            outbox.removeAll { $0.id == message.id }
            if let index = stored.firstIndex(where: { $0.id == message.id }) {
                stored[index] = message
            } else {
                insert(message)
            }
        }
    }

    mutating func discard(_ messageId: String) {
        outbox.removeAll { $0.id == messageId }
    }

    func contains(_ messageId: String) -> Bool {
        stored.contains { $0.id == messageId } || outbox.contains { $0.id == messageId }
    }

    func message(_ messageId: String) -> ChatMessage? {
        stored.first { $0.id == messageId } ?? outbox.first { $0.id == messageId }
    }

    /// A message changed: edited, deleted, reacted to, pinned or starred. It keeps its place; a
    /// change to a message outside the pages held waits until that page is read, which brings it.
    mutating func update(_ message: ChatMessage) {
        if let index = stored.firstIndex(where: { $0.id == message.id }) {
            stored[index] = message
        } else if let index = outbox.firstIndex(where: { $0.id == message.id }) {
            outbox[index] = message
        }
    }

    /// Messages that left by themselves, as disappearing ones do, or that the person deleted for
    /// themselves.
    mutating func remove(_ ids: some Sequence<String>) {
        let gone = Set(ids)
        stored.removeAll { gone.contains($0.id) }
        outbox.removeAll { gone.contains($0.id) }
    }

    /// Moves the ticks of the person's messages up to what every other member received and read.
    /// A tick never goes back: a late delivery after a read leaves the read.
    mutating func apply(deliveredSeq: UInt64, readSeq: UInt64) {
        for index in stored.indices where stored[index].own {
            let seq = stored[index].seq
            let reached: Delivery? = seq <= readSeq ? .read : (seq <= deliveredSeq ? .delivered : nil)
            guard let reached, Self.rank(reached) > Self.rank(stored[index].delivery) else { continue }
            stored[index].delivery = reached
        }
    }

    private static func rank(_ delivery: Delivery?) -> Int {
        switch delivery {
        case .read?: 3
        case .delivered?: 2
        case .sent?: 1
        default: 0
        }
    }
}
