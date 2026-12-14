import Foundation
import Observation

/// One open conversation: the newest page of its history, the older pages read as the person
/// scrolls up, the texts still in the outbox, where unread messages started when it opened, and
/// how many messages came while the person read older ones.
@MainActor
@Observable
final class Timeline {
    let roomId: String
    private(set) var entries = TimelineEntries()
    private(set) var moreBefore = false
    private(set) var loaded = false
    private(set) var loadingOlder = false
    /// The id of the first message the person had not read when the room opened. The unread
    /// separator stays above it for as long as the conversation is open.
    private(set) var unreadFrom: String?
    /// True once the list stands where it opens, at the newest message or the first unread one;
    /// nothing counts as read before.
    var settled = false
    /// True while the oldest message held is within a screen of the viewport, where older pages load.
    var nearOldest = false
    /// True while the newest message is in view; messages that come meanwhile keep it there.
    var atBottom = false {
        didSet { if atBottom { newWhileAway = 0 } }
    }
    /// Messages of others that came while the person read older ones, for the jump button.
    private(set) var newWhileAway = 0
    /// Bumped when the person sends, so the list scrolls down to the text it just showed.
    private(set) var sentCount = 0
    /// Bumped when the list goes back down to the newest messages: after a jump far back, or when
    /// a bar above it took room while the newest message was in view.
    private(set) var returnCount = 0
    /// The message the list moves to, from a quote, a pin, a star or a search; a new value each time.
    private(set) var focus: Focus?
    /// The message shown highlighted for a moment after the list moved to it.
    private(set) var highlighted: String?
    /// True while the list holds a stretch of older history without the newest messages, after a
    /// jump far back; new messages then wait until the person goes back down.
    private(set) var detached = false
    /// How far each attachment's bytes got, by attachment id, from the core's Transfer events.
    private(set) var transfers: [String: TransferProgress] = [:]

    @ObservationIgnored private let client: BuccanetClient

    /// Messages a page holds; the core caps a page at 200.
    static let pageSize: UInt32 = 50
    private static let pageMax: UInt32 = 200
    /// How many messages a jump reads back through before it reads the stretch around the target alone.
    private static let jumpReach = 1_000
    /// Messages on each side of a jump target read with it.
    private static let windowRadius: UInt32 = 40

    init(roomId: String, client: BuccanetClient) {
        self.roomId = roomId
        self.client = client
    }

    var messages: [ChatMessage] { entries.all }

    /// Reads the newest page, large enough to reach the first unread message, and the outbox.
    func load(readSeq: UInt64, unread: UInt32) async {
        let limit = min(max(Self.pageSize, unread + 20), Self.pageMax)
        guard let page = try? await client.messagesPage(roomId: roomId, beforeSeq: nil, limit: limit) else { return }
        entries = TimelineEntries()
        entries.prepend(page.messages)
        entries.setOutbox((try? await client.outbox(roomId: roomId)) ?? [])
        moreBefore = page.moreBefore
        detached = false
        if unread > 0 {
            unreadFrom = page.messages.first { $0.seq > readSeq && !$0.own }?.id
        }
        loaded = true
    }

    /// Reads the page before the oldest message held, once at a time.
    func loadOlder() async {
        guard moreBefore, !loadingOlder, let oldest = entries.oldestSeq else { return }
        loadingOlder = true
        defer { loadingOlder = false }
        guard let page = try? await client.messagesPage(roomId: roomId, beforeSeq: oldest, limit: Self.pageSize) else { return }
        entries.prepend(page.messages)
        moreBefore = page.moreBefore
    }

    /// A message the relay ordered. Another device of the person sends its own texts without
    /// ticks in the event, so the core's page gives them theirs.
    func receive(_ message: ChatMessage) async {
        var message = message
        if message.own && message.delivery == nil,
           let page = try? await client.messagesPage(roomId: roomId, beforeSeq: message.seq + 1, limit: 1),
           let read = page.messages.last, read.id == message.id {
            message = read
        }
        if detached {
            if !message.own { newWhileAway += 1 }
            return
        }
        guard entries.insert(message) else { return }
        if !atBottom && !message.own { newWhileAway += 1 }
    }

    func update(_ message: ChatMessage) {
        entries.update(message)
    }

    func remove(_ ids: [String]) {
        entries.remove(ids)
    }

    func transfer(_ attachmentId: String, done: UInt32, total: UInt32) {
        transfers[attachmentId] = TransferProgress(done: done, total: total)
    }

    /// Reads one message again from the core, as after a change the relay refused, or after an
    /// Undo brought back a message deleted for the person.
    func reread(_ messageId: String) async {
        guard let page = try? await client.messageWindow(roomId: roomId, messageId: messageId, radius: 0),
              let message = page.messages.first(where: { $0.id == messageId }) else { return }
        if entries.contains(messageId) {
            entries.update(message)
        } else if Self.holds(message.seq, oldest: entries.oldestSeq, moreBefore: moreBefore) {
            entries.insert(message)
        }
    }

    /// Whether a message read again belongs in the stretch on screen: at or after its oldest
    /// message, or anywhere once the stretch reaches back to the room's first message, as for the
    /// oldest message brought back by Undo.
    static func holds(_ seq: UInt64, oldest: UInt64?, moreBefore: Bool) -> Bool {
        guard let oldest else { return true }
        return seq >= oldest || !moreBefore
    }

    /// Moves the list to a message: the pages before it are read when it is close enough, the
    /// stretch around it alone when it is far back. False when the device no longer holds it.
    @discardableResult
    func jump(to messageId: String) async -> Bool {
        while !entries.contains(messageId), moreBefore, entries.all.count < Self.jumpReach {
            guard let oldest = entries.oldestSeq,
                  let page = try? await client.messagesPage(roomId: roomId, beforeSeq: oldest, limit: Self.pageMax) else { break }
            entries.prepend(page.messages)
            moreBefore = page.moreBefore
        }
        if !entries.contains(messageId) {
            guard let window = try? await client.messageWindow(roomId: roomId, messageId: messageId, radius: Self.windowRadius) else { return false }
            entries = TimelineEntries()
            entries.prepend(window.messages)
            moreBefore = window.moreBefore
            detached = true
        }
        focus = Focus(messageId: messageId)
        highlighted = messageId
        Task {
            try? await Task.sleep(for: .seconds(1.6))
            if highlighted == messageId { highlighted = nil }
        }
        return true
    }

    /// Back to the newest messages after a jump far back.
    func returnToLatest() async {
        guard detached else { return }
        await load(readSeq: 0, unread: 0)
        newWhileAway = 0
        returnCount += 1
    }

    /// Keeps the newest message in view when something above the list takes room, as the pinned
    /// bar does when a message is pinned.
    func holdNewest() {
        if atBottom { returnCount += 1 }
    }

    func apply(outgoing message: ChatMessage) {
        entries.apply(outgoing: message)
    }

    func apply(deliveredSeq: UInt64, readSeq: UInt64) {
        entries.apply(deliveredSeq: deliveredSeq, readSeq: readSeq)
    }

    /// A text the person just wrote, shown at once with its clock.
    func show(queued message: ChatMessage) {
        entries.apply(outgoing: message)
        sentCount += 1
    }

    func discard(_ messageId: String) {
        entries.discard(messageId)
    }
}

/// A move of the list to one message; each jump is a new value, so jumping twice to the same
/// message moves the list twice.
struct Focus: Equatable {
    let messageId: String
    let token = UUID()
}

/// How far an attachment's bytes got: `done` of `total` chunks.
struct TransferProgress: Equatable {
    let done: UInt32
    let total: UInt32

    var fraction: Double { total == 0 ? 0 : Double(done) / Double(total) }
}
