import SwiftUI

/// The photos, videos, voice messages and files a message carries, above its caption. Photos and
/// videos take their final shape before a byte arrives; several of them make an album. A tap on a
/// photo or a video opens the viewer at it.
struct MessageAttachments: View {
    @Environment(\.theme) private var theme
    let message: ChatMessage
    @State private var viewing: ViewerItem?

    private var visual: [AttachmentView] { message.attachments.filter { $0.kind == .image || $0.kind == .video } }
    private var voices: [AttachmentView] { message.attachments.filter { $0.kind == .voice } }
    private var files: [AttachmentView] { message.attachments.filter { $0.kind == .file || $0.kind == .audio } }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            if visual.count == 1, let only = visual.first {
                AttachmentTile(message: message, attachment: only, shape: .single) { open(only) }
            } else if visual.count > 1 {
                AlbumGrid(message: message, attachments: visual, open: open)
            }
            ForEach(voices, id: \.id) { VoiceBubble(message: message, attachment: $0) }
            ForEach(files, id: \.id) { FileAttachmentRow(message: message, attachment: $0) }
        }
        .modifier(ViewerPresentation(roomId: message.roomId, viewing: $viewing))
    }

    private func open(_ attachment: AttachmentView) {
        viewing = ViewerItem(message: message, attachment: attachment)
    }
}

/// Several photos or videos sent together: a grid of up to four squares, the last one counting
/// those that do not fit. Each square opens its own item.
private struct AlbumGrid: View {
    let message: ChatMessage
    let attachments: [AttachmentView]
    let open: (AttachmentView) -> Void

    private static let shown = 4

    var body: some View {
        let cells = Array(attachments.prefix(Self.shown))
        let more = attachments.count - cells.count
        Grid(horizontalSpacing: Space.xs / 2, verticalSpacing: Space.xs / 2) {
            // Each row is named by its first attachment.
            ForEach(stride(from: 0, to: cells.count, by: 2).map { AlbumRow(start: $0, id: cells[$0].id) }) { row in
                GridRow {
                    ForEach(cells[row.start..<min(row.start + 2, cells.count)], id: \.id) { attachment in
                        let last = attachment.id == cells.last?.id && more > 0
                        AttachmentTile(message: message, attachment: attachment, shape: .square, extra: last ? more : 0) { open(attachment) }
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(String(localized: "Album of \(attachments.count) items"))
    }
}

/// How the viewer comes up: full screen on the iPhone, a large sheet on the Mac.
private struct ViewerPresentation: ViewModifier {
    let roomId: String
    @Binding var viewing: ViewerItem?

    func body(content: Content) -> some View {
        #if os(iOS)
        content.fullScreenCover(item: $viewing) { MediaViewer(roomId: roomId, start: $0).themed() }
        #else
        content.sheet(item: $viewing) { MediaViewer(roomId: roomId, start: $0).themed().frame(minWidth: 820, minHeight: 620) }
        #endif
    }
}

/// A row of an album's grid, named by the attachment it starts with.
private struct AlbumRow: Identifiable {
    let start: Int
    let id: String
}
