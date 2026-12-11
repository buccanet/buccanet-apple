import SwiftUI

/// One photo or video in a bubble. Its frame comes from the size the message carries, so the
/// conversation never moves when the picture arrives: the thumbnail shows first, then the image.
/// A ring follows the bytes going out or coming in; a video shows its length and a play mark.
struct AttachmentTile: View {
    enum Shape {
        case single
        case square
    }

    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let message: ChatMessage
    let attachment: AttachmentView
    let shape: Shape
    var extra = 0
    let open: () -> Void
    @State private var image: CGImage?

    /// The widest a single photo stands in a bubble, and the side of an album's square.
    static let width: CGFloat = 248
    static let square: CGFloat = 122
    /// The pixels decoded for the bubble: twice its width, for Retina screens.
    private static let decodeSide = 640

    var body: some View {
        let size = frameSize
        Button(action: open) {
            ZStack {
                Rectangle().fill(theme.palette.quietFill)
                if let image {
                    Image(decorative: image, scale: 1).resizable().scaledToFill()
                }
                overlay
            }
            .frame(width: size.width, height: size.height)
            .clipShape(RoundedRectangle(cornerRadius: Radius.card - Space.xs, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier("attachment-\(attachment.kind == .video ? "video" : "image")")
        .task(id: "\(attachment.id)/\(attachment.state)") { await load() }
    }

    /// A single photo keeps its proportions within sensible bounds; an album cell is square.
    private var frameSize: CGSize {
        guard shape == .single else { return CGSize(width: Self.square, height: Self.square) }
        let width = Double(attachment.width ?? 4), height = Double(attachment.height ?? 3)
        let ratio = min(max(height / max(width, 1), 0.5), 1.6)
        return CGSize(width: Self.width, height: (Self.width * ratio).rounded())
    }

    @ViewBuilder
    private var overlay: some View {
        if extra > 0 {
            Color.black.opacity(0.45)
            Text(verbatim: "+\(extra)").font(theme.level(.title)).foregroundStyle(.white)
        } else if let status = TransferProgressRing.status(message, attachment, session) {
            TransferProgressRing(status: status, stop: TransferProgressRing.stopper(message, attachment, session))
        } else if attachment.state == .failed {
            TransferFailedMark(message: message, attachment: attachment)
        } else if attachment.kind == .video {
            VideoMark(durationMs: attachment.durationMs)
        }
    }

    private var label: String {
        if attachment.kind == .video {
            return String(localized: "Video, \(MediaFormat.duration(ms: attachment.durationMs ?? 0))")
        }
        return attachment.name.map { String(localized: "Photo, \($0)") } ?? String(localized: "Photo")
    }

    /// The thumbnail at once, then the image, or a video's frame, once its bytes are on this device.
    private func load() async {
        let full = "\(attachment.id)/full"
        if let cached = MediaCache.shared.image(full) {
            image = cached
            return
        }
        if image == nil, let cached = MediaCache.shared.image(attachment.id) {
            image = cached
        } else if image == nil, let bytes = await session.mediaThumbnail(attachment.id), let decoded = await MediaCache.decode(bytes, longestSide: 96) {
            MediaCache.shared.keep(decoded, as: attachment.id)
            image = decoded
        }
        guard attachment.state == .ready || message.own, let bytes = await session.media(attachment.id) else { return }
        let decoded = attachment.kind == .video
            ? await VideoPreparation.frame(of: attachment, bytes: bytes, longestSide: Self.decodeSide)
            : await MediaCache.decode(bytes, longestSide: Self.decodeSide)
        guard let decoded else { return }
        MediaCache.shared.keep(decoded, as: full)
        image = decoded
    }
}

/// The play mark and the length of a video.
private struct VideoMark: View {
    @Environment(\.theme) private var theme
    let durationMs: UInt64?

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Image(systemName: "play.fill")
                .font(theme.level(.title))
                .foregroundStyle(.white)
                .padding(Space.md)
                .background(.black.opacity(0.45), in: Circle())
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if let durationMs {
                Text(verbatim: MediaFormat.duration(ms: durationMs))
                    .font(theme.level(.small, .semibold).monospacedDigit())
                    .foregroundStyle(.white)
                    .padding(.horizontal, Space.xs)
                    .background(.black.opacity(0.45), in: Capsule())
                    .padding(Space.xs)
            }
        }
    }
}
