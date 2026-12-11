import Foundation

/// How a message without a caption reads where its pictures cannot show: in the room list, in a
/// notification, in a quote.
enum MediaWording {
    static func summary(_ attachments: [AttachmentView]) -> String {
        guard let first = attachments.first else { return "" }
        let images = attachments.filter { $0.kind == .image }.count
        let videos = attachments.filter { $0.kind == .video }.count
        switch first.kind {
        case .voice:
            return String(localized: "Voice message (\(MediaFormat.duration(ms: first.durationMs ?? 0)))")
        case .file, .audio:
            return attachments.count == 1 ? (first.name ?? String(localized: "File")) : String(localized: "\(attachments.count) files")
        case .image, .video:
            if videos == 0 { return images == 1 ? String(localized: "Photo") : String(localized: "\(images) photos") }
            if images == 0 { return videos == 1 ? String(localized: "Video") : String(localized: "\(videos) videos") }
            return String(localized: "\(images + videos) photos and videos")
        }
    }

    /// The text a message shows outside its bubble: its caption, else what it carries.
    static func line(_ message: ChatMessage) -> String {
        message.text.isEmpty ? summary(message.attachments) : message.text
    }
}
