import Foundation
import os

/// Photos, videos, voice messages and files: the session prepares them off the main actor, puts
/// each message in the outbox, and reads the bytes the core keeps in the media folder.
extension Session {
    /// Prepares the picked items and queues them, in order. Nothing is sent when one of them
    /// cannot be prepared; the notice says which. True once every message is in the outbox.
    func send(_ items: [MediaItem], hd: Bool, to roomId: String, replyTo: String?) async -> Bool {
        let messages: [AttachmentDrafting.Outgoing]
        do {
            messages = try await Task.detached(priority: .userInitiated) { try await AttachmentDrafting.messages(items, hd: hd) }.value
        } catch {
            notice = (error as? LocalizedError)?.errorDescription ?? ErrorWording.other
            return false
        }
        for (index, message) in messages.enumerated() {
            guard await queue(message.drafts, caption: message.caption, to: roomId, replyTo: index == 0 ? replyTo : nil) else { return false }
        }
        return true
    }

    /// Queues prepared attachments as one message and shows it at once.
    func queue(_ drafts: [AttachmentDraft], caption: String, to roomId: String, replyTo: String?) async -> Bool {
        guard let client else { return false }
        do {
            let message = try await client.queueMedia(roomId: roomId, caption: caption, drafts: drafts, replyTo: replyTo)
            timelines[roomId]?.show(queued: message)
            await refreshRooms()
            return true
        } catch {
            Logger(subsystem: "chat.buccanet", category: "media").error("queueing media failed: \(error.localizedDescription)")
            notice = ErrorWording.message(for: error)
            return false
        }
    }

    /// The whole bytes of an attachment, once they arrived.
    /// Stops sending one of the person's attachments; Resume carries on from the first chunk not sent.
    func cancelUpload(_ attachmentId: String, in roomId: String) async {
        await perform { try await $0.cancelUpload(roomId: roomId, attachmentId: attachmentId) }
    }

    func resumeUpload(_ attachmentId: String, in roomId: String) async {
        await perform { try await $0.resumeUpload(roomId: roomId, attachmentId: attachmentId) }
    }

    func media(_ attachmentId: String) async -> Data? {
        await client?.media(attachmentId: attachmentId)
    }

    func mediaThumbnail(_ attachmentId: String) async -> Data? {
        await client?.mediaThumbnail(attachmentId: attachmentId)
    }

    /// The photos and videos of a room on screen, oldest first, for the viewer to move between.
    func visualMedia(in roomId: String) -> [ViewerItem] {
        (timelines[roomId]?.messages ?? []).flatMap { message in
            message.attachments.filter { $0.kind == .image || $0.kind == .video }.map { ViewerItem(message: message, attachment: $0) }
        }
    }
}

/// One photo or video the viewer shows, with the message it belongs to.
struct ViewerItem: Identifiable, Hashable {
    let message: ChatMessage
    let attachment: AttachmentView

    var id: String { attachment.id }
}
