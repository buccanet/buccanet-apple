import Foundation
import os

/// Messages in a conversation: sending through the outbox, the ticks, drafts and typing, and the
/// conversations on screen that the core's events keep current.
extension Session {
    /// Opens a conversation's timeline and keeps it current until the conversation closes.
    func openTimeline(_ room: RoomInfo) async -> Timeline? {
        guard let client else { return nil }
        let timeline = Timeline(roomId: room.roomId, client: client)
        timelines[room.roomId] = timeline
        await timeline.load(readSeq: room.readSeq, unread: room.unread)
        return timeline
    }

    func closeTimeline(_ timeline: Timeline) {
        if timelines[timeline.roomId] === timeline { timelines[timeline.roomId] = nil }
    }

    /// Reads a conversation on screen again, as when a member shared earlier history.
    func reloadTimeline(_ roomId: String) async {
        guard let timeline = timelines[roomId], let room = rooms.first(where: { $0.roomId == roomId }) else { return }
        await timeline.load(readSeq: room.readSeq, unread: 0)
    }

    /// Puts a text in the outbox and shows it at once with its clock; the open stream sends it.
    /// A text the core refuses to queue stays in the composer, with the reason in the notice.
    func send(_ text: String, to roomId: String) async -> Bool {
        guard let client else { return false }
        do {
            let message = try await client.queueText(roomId: roomId, text: text)
            timelines[roomId]?.show(queued: message)
            await refreshRooms()
            return true
        } catch {
            notice = ErrorWording.message(for: error)
            return false
        }
    }

    func retry(_ message: ChatMessage) async {
        guard let client else { return }
        do {
            let pending = try await client.retryMessage(roomId: message.roomId, messageId: message.id)
            timelines[message.roomId]?.apply(outgoing: pending)
        } catch {
            notice = ErrorWording.message(for: error)
        }
    }

    func discard(_ message: ChatMessage) async {
        guard let client else { return }
        do {
            try await client.discardMessage(roomId: message.roomId, messageId: message.id)
            timelines[message.roomId]?.discard(message.id)
            await refreshRooms()
        } catch {
            notice = ErrorWording.message(for: error)
        }
    }

    /// Keeps what the person writes in a room, so it comes back on the next open and the room list
    /// shows it. The composer calls it at a measured pace.
    func setDraft(_ text: String, in roomId: String) async {
        do {
            try await client?.setDraft(roomId: roomId, text: text)
        } catch {
            Logger(subsystem: "chat.buccanet", category: "draft").warning("keeping the draft failed: \(error.localizedDescription)")
        }
    }

    /// Tells the room the person types, or stopped; the core paces the signals.
    func setTyping(_ typing: Bool, in roomId: String) {
        guard let client else { return }
        Task.detached { try? await client.setTyping(roomId: roomId, active: typing) }
    }

    /// Marks the room read up to `seq`, the newest message on screen; a failure only costs the
    /// unread count.
    func markRead(_ roomId: String, upTo seq: UInt64) async {
        guard let client, let room = rooms.first(where: { $0.roomId == roomId }) else { return }
        if room.unread == 0 && room.readSeq >= seq { return }
        do {
            let read = try await client.markRead(roomId: roomId, seq: seq)
            if let index = rooms.firstIndex(where: { $0.roomId == roomId }) { rooms[index] = read }
        } catch {
            Logger(subsystem: "chat.buccanet", category: "read").warning("marking read failed: \(error.localizedDescription)")
        }
    }

    /// A message ordered by the relay, a text of this device moving through the outbox, or ticks
    /// moving up: the conversation on screen takes it, and the room list reads its preview again.
    func applyMessages(_ event: ClientEvent) async {
        switch event {
        case let .message(message):
            await timelines[message.roomId]?.receive(message)
        case let .outgoing(message):
            timelines[message.roomId]?.apply(outgoing: message)
        case let .delivery(roomId, deliveredSeq, readSeq):
            timelines[roomId]?.apply(deliveredSeq: deliveredSeq, readSeq: readSeq)
        default:
            return
        }
        await refreshRooms()
    }
}
