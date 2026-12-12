import Foundation
import UniformTypeIdentifiers

/// Prepares picked items for the core, one at a time so a long video never holds several large
/// files in memory at once, and groups them into messages by caption.
enum AttachmentDrafting {
    enum Failure: LocalizedError {
        case unreadable(String)
        case tooLarge(String)

        var errorDescription: String? {
            switch self {
            case let .unreadable(name): String(localized: "\(name) could not be read.")
            case let .tooLarge(name): String(localized: "\(name) is over \(AttachmentLimit.size), the most an attachment can hold.")
            }
        }
    }

    /// One message to queue: its caption and its attachments.
    struct Outgoing: Sendable {
        let caption: String
        let drafts: [AttachmentDraft]
    }

    /// The core carries one caption per message. Items without captions travel together under the
    /// one caption written, as an album; when several items have their own caption, each goes as a
    /// message of its own with it.
    static func group(_ items: [MediaItem]) -> [[MediaItem]] {
        let captioned = items.filter { !$0.caption.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        return captioned.count > 1 ? items.map { [$0] } : [items]
    }

    static func messages(_ items: [MediaItem], hd: Bool) async throws -> [Outgoing] {
        var out: [Outgoing] = []
        for group in group(items) {
            var drafts: [AttachmentDraft] = []
            for item in group { drafts.append(try await draft(item, hd: hd)) }
            let caption = group.map(\.caption).first { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } ?? ""
            out.append(Outgoing(caption: caption.trimmingCharacters(in: .whitespacesAndNewlines), drafts: drafts))
        }
        return out
    }

    static func draft(_ item: MediaItem, hd: Bool) async throws -> AttachmentDraft {
        switch item.kind {
        case .image: try image(item, hd: hd)
        case .video: try await video(item, hd: hd)
        case .file: try file(item)
        }
    }

    private static func image(_ item: MediaItem, hd: Bool) throws -> AttachmentDraft {
        let side = hd ? ImagePreparation.hdSide : ImagePreparation.standardSide
        // Cropping needs the pixels the crop keeps at full size, so an edited image decodes larger.
        let decodeSide = item.edits.isEmpty ? side : side * 2
        guard let data = try? Data(contentsOf: item.file), let decoded = ImagePreparation.decode(data, longestSide: decodeSide),
              let prepared = ImagePreparation.prepare(ImageRendering.render(decoded, item.edits), hd: hd) else {
            throw Failure.unreadable(item.name)
        }
        let name = (item.name as NSString).deletingPathExtension + ".jpg"
        return AttachmentDraft(
            kind: .image, mime: "image/jpeg", name: name, bytes: prepared.jpeg, width: UInt32(prepared.width),
            height: UInt32(prepared.height), durationMs: nil, waveform: Data(), thumbnail: prepared.thumbnail
        )
    }

    private static func video(_ item: MediaItem, hd: Bool) async throws -> AttachmentDraft {
        let prepared: VideoPreparation.Prepared
        do {
            prepared = try await VideoPreparation.prepare(item.file, hd: hd)
        } catch VideoPreparation.Failure.tooLong {
            throw Failure.tooLarge(item.name)
        } catch {
            throw Failure.unreadable(item.name)
        }
        defer { try? FileManager.default.removeItem(at: prepared.file) }
        let bytes = try Data(contentsOf: prepared.file)
        let name = (item.name as NSString).deletingPathExtension + ".mp4"
        return AttachmentDraft(
            kind: .video, mime: "video/mp4", name: name, bytes: bytes, width: UInt32(prepared.width),
            height: UInt32(prepared.height), durationMs: prepared.durationMs, waveform: Data(), thumbnail: prepared.thumbnail
        )
    }

    private static func file(_ item: MediaItem) throws -> AttachmentDraft {
        guard let bytes = try? Data(contentsOf: item.file), !bytes.isEmpty else { throw Failure.unreadable(item.name) }
        guard bytes.count <= VideoPreparation.limit else { throw Failure.tooLarge(item.name) }
        let mime = item.type.preferredMIMEType ?? "application/octet-stream"
        let kind: AttachmentKind = item.type.conforms(to: .audio) ? .audio : .file
        return AttachmentDraft(
            kind: kind, mime: mime, name: item.name, bytes: bytes, width: nil, height: nil, durationMs: nil,
            waveform: Data(), thumbnail: Data()
        )
    }
}

/// The largest attachment, as the core sets it, in the person's units.
enum AttachmentLimit {
    static var size: String {
        ByteCountFormatter.string(fromByteCount: Int64(attachmentMaxBytes()), countStyle: .binary)
    }
}
