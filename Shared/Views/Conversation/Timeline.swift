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

    @ObservationIgnored private let client: BuccanetClient

    /// Messages a page holds; the core caps a page at 200.
    static let pageSize: UInt32 = 50
    private static let pageMax: UInt32 = 200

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
        guard entries.insert(message) else { return }
        if !atBottom && !message.own { newWhileAway += 1 }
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
