import Foundation

/// Changes to messages: replies, edits, deletions, reactions, pins, stars and forwards. Each shows
/// at once in the conversation on screen; the core sends it and reverts it when the relay refuses.
extension Session {
    /// What the person may do to a message now; nothing while the device is closed.
    func actions(for message: ChatMessage) async -> MessageActions? {
        guard let client, message.seq > 0 || message.delivery != nil else { return nil }
        return try? await client.messageActions(roomId: message.roomId, messageId: message.id)
    }

    func reply(_ text: String, to messageId: String, in roomId: String) async -> Bool {
        await perform { client in
            let message = try await client.queueReply(roomId: roomId, text: text, replyTo: messageId)
            self.timelines[roomId]?.show(queued: message)
        }
    }

    /// Sends a text with the preview of its first link, answering a message when set.
    func send(_ text: String, to roomId: String, replyTo: String?, preview: LinkPreview) async -> Bool {
        await perform { client in
            let message = try await client.queueWithPreview(roomId: roomId, text: text, replyTo: replyTo, preview: preview)
            self.timelines[roomId]?.show(queued: message)
        }
    }

    func edit(_ messageId: String, in roomId: String, to text: String) async -> Bool {
        await perform { client in
            self.timelines[roomId]?.update(try await client.editMessage(roomId: roomId, messageId: messageId, text: text))
        }
    }

    /// Takes the person's reaction back when it is the emoji already chosen, else sets it.
    func react(_ emoji: String, to message: ChatMessage) async {
        let mine = message.reactions.first(where: \.mine)?.emoji
        let chosen = mine == emoji ? "" : emoji
        await perform { client in
            self.timelines[message.roomId]?.update(try await client.react(roomId: message.roomId, messageId: message.id, emoji: chosen))
        }
    }

    func deleteForEveryone(_ message: ChatMessage) async {
        await perform { client in
            try await client.deleteForEveryone(roomId: message.roomId, messageId: message.id)
        }
    }

    /// Hides messages on the person's devices; `undoDeleteForMe` brings them back.
    func deleteForMe(_ messages: [ChatMessage]) async {
        guard let roomId = messages.first?.roomId else { return }
        await perform { client in
            for message in messages {
                try await client.deleteForMe(roomId: roomId, messageId: message.id)
            }
            self.timelines[roomId]?.remove(messages.map(\.id))
        }
    }

    func undoDeleteForMe(_ messages: [ChatMessage]) async {
        guard let roomId = messages.first?.roomId else { return }
        await perform { client in
            for message in messages {
                try await client.undoDeleteForMe(roomId: roomId, messageId: message.id)
                await self.timelines[roomId]?.reread(message.id)
            }
        }
    }

    func setStarred(_ starred: Bool, _ messages: [ChatMessage]) async {
        guard let roomId = messages.first?.roomId else { return }
        await perform { client in
            for message in messages {
                self.timelines[roomId]?.update(try await client.setStarred(roomId: roomId, messageId: message.id, starred: starred))
            }
        }
    }

    /// Pins a message for its room's members for a while; a duration of zero unpins it.
    func pin(_ message: ChatMessage, for duration: Duration) async {
        let ms = UInt64(duration.components.seconds) * 1_000
        await perform { client in
            self.timelines[message.roomId]?.update(try await client.pinMessage(roomId: message.roomId, messageId: message.id, durationMs: ms))
        }
    }

    /// Sends messages into other rooms, oldest first, each marked as forwarded.
    func forward(_ messages: [ChatMessage], to roomIds: [String]) async -> Bool {
        guard let roomId = messages.first?.roomId else { return false }
        return await perform { client in
            for message in messages {
                for sent in try await client.forwardMessage(roomId: roomId, messageId: message.id, toRooms: roomIds) {
                    self.timelines[sent.roomId]?.show(queued: sent)
                }
            }
        }
    }

    /// The members a message names, to highlight and link in its text.
    func mentions(in message: ChatMessage) -> [MessageFormatting.Mention] {
        guard !message.mentions.isEmpty, let room = rooms.first(where: { $0.roomId == message.roomId }) else { return [] }
        return room.members.filter { message.mentions.contains($0.deviceId) }.map { MessageFormatting.Mention(name: $0.name, deviceId: $0.deviceId) }
    }

    func starredMessages() async -> [ChatMessage] {
        await client?.starredMessages() ?? []
    }

    func reactions(to message: ChatMessage) async -> [ReactionDetail] {
        (try? await client?.reactions(roomId: message.roomId, messageId: message.id)) ?? []
    }

    func receipts(of message: ChatMessage) async -> [Receipt] {
        (try? await client?.receipts(roomId: message.roomId, messageId: message.id)) ?? []
    }

    /// Runs a change with the client, then reads the room list again for its preview and pins. A
    /// failure shows in the notice; false tells the caller to keep what the person wrote.
    @discardableResult
    func perform(_ body: (BuccanetClient) async throws -> Void) async -> Bool {
        guard let client else { return false }
        do {
            try await body(client)
            await refreshRooms()
            return true
        } catch {
            notice = ErrorWording.message(for: error)
            return false
        }
    }
}
