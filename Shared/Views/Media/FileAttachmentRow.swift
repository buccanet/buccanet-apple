import QuickLook
import SwiftUI
import UniformTypeIdentifiers

/// A document in a bubble: an icon for its type, its name cut in the middle so the extension
/// stays, its size, and how far its bytes got. A tap opens it in Quick Look, which previews and
/// shares it with the system's own tools; while the person's own file goes out a tap stops it,
/// and once stopped or failed a tap resumes it.
struct FileAttachmentRow: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let message: ChatMessage
    let attachment: AttachmentView
    @State private var preview: URL?
    @State private var opening = false

    var body: some View {
        let ink = message.own ? theme.palette.onAction : theme.palette.ink
        Button(action: tapped) {
            HStack(spacing: Space.md) {
                ZStack {
                    RoundedRectangle(cornerRadius: Radius.tail, style: .continuous).fill(ink.opacity(0.12))
                    if let status = TransferProgressRing.status(message, attachment, session) {
                        TransferProgressRing(status: status, stop: stopper).scaleEffect(0.8)
                    } else if resumable {
                        Image(systemName: "arrow.clockwise").font(theme.level(.heading)).foregroundStyle(ink)
                    } else if opening {
                        ProgressView()
                    } else {
                        Image(systemName: symbol).font(theme.level(.heading)).foregroundStyle(ink)
                    }
                }
                .frame(width: Size.touch, height: Size.touch)
                VStack(alignment: .leading, spacing: Space.xs / 2) {
                    Text(attachment.name ?? String(localized: "File"))
                        .font(theme.level(.body, .semibold))
                        .foregroundStyle(ink)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(detail).font(theme.level(.meta)).foregroundStyle(ink.opacity(0.75))
                }
                Spacer(minLength: 0)
            }
            .frame(minWidth: 200, maxWidth: AttachmentTile.width)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(attachment.state != .ready && !message.own)
        .quickLookPreview($preview)
        .accessibilityIdentifier("attachment-file")
    }

    /// Stops the person's own file on its way out; nil for anything else.
    private var stopper: (() -> Void)? {
        TransferProgressRing.stopper(message, attachment, session)
    }

    /// The person's own file stopped or failed after its message went out, which Resume carries on.
    private var resumable: Bool {
        message.own && message.delivery != .failed && attachment.state == .failed
    }

    private func tapped() {
        if let stopper {
            stopper()
        } else if resumable {
            Task { await session.resumeUpload(attachment.id, in: message.roomId) }
        } else {
            open()
        }
    }

    /// The size, the type, and a word on a file that failed.
    private var detail: String {
        let type = UTType(mimeType: attachment.mime)?.localizedDescription ?? attachment.mime
        if resumable { return String(localized: "Stopped. Tap to resume") }
        if attachment.state == .failed { return String(localized: "Not available") }
        return "\(MediaFormat.size(attachment.size)) · \(type)"
    }

    private var symbol: String {
        guard let type = UTType(mimeType: attachment.mime) else { return "doc" }
        if type.conforms(to: .pdf) { return "doc.richtext" }
        if type.conforms(to: .audio) { return "waveform" }
        if type.conforms(to: .archive) { return "doc.zipper" }
        if type.conforms(to: .spreadsheet) { return "tablecells" }
        if type.conforms(to: .presentation) { return "rectangle.on.rectangle" }
        if type.conforms(to: .text) { return "doc.text" }
        return "doc"
    }

    private func open() {
        guard !opening else { return }
        opening = true
        Task {
            defer { opening = false }
            guard let bytes = await session.media(attachment.id) else {
                session.notice = String(localized: "This file is not on this device yet.")
                return
            }
            preview = try? MediaCache.file(for: attachment, bytes: bytes)
        }
    }
}
