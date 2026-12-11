import AVKit
import PhotosUI
import SwiftUI

/// What the person picked, before it leaves: each item large with its own caption, a strip to move
/// between them, add more or remove one, crop, rotate and draw on photos, trim videos on the
/// iPhone, and the HD choice. Send closes the preview and the items are prepared off the main
/// actor and queued; closing sends nothing.
struct MediaPreview: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    @State private var items: [MediaItem]
    @State private var selected: UUID?
    @State private var hd = false
    @State private var mode: EditMode = .view
    @State private var more: [PhotosPickerItem] = []
    @State private var addingMore = false
    let roomId: String
    let replyTo: String?

    enum EditMode {
        case view, crop, draw
    }

    init(items: [MediaItem], roomId: String, replyTo: String?) {
        _items = State(initialValue: items)
        _selected = State(initialValue: items.first?.id)
        self.roomId = roomId
        self.replyTo = replyTo
    }

    private var index: Int? { items.firstIndex { $0.id == selected } }

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            stage.frame(maxWidth: .infinity, maxHeight: .infinity)
            if mode == .view { footer }
        }
        .background(Color.black.ignoresSafeArea())
        .photosPicker(isPresented: $addingMore, selection: $more, maxSelectionCount: 10, selectionBehavior: .ordered, matching: .any(of: [.images, .videos]))
        .onChange(of: more) { Task { await addPicked() } }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("media-preview")
    }

    private var toolbar: some View {
        HStack(spacing: Space.md) {
            if mode == .view {
                ViewerButton(symbol: "xmark", label: "Cancel") { dismiss() }.accessibilityIdentifier("preview-cancel")
                Spacer()
                if let index, items[index].kind == .image {
                    ViewerButton(symbol: "crop.rotate", label: "Crop and rotate") { mode = .crop }.accessibilityIdentifier("preview-crop")
                    ViewerButton(symbol: "pencil.tip", label: "Draw") { mode = .draw }.accessibilityIdentifier("preview-draw")
                }
                #if os(iOS)
                if let index, items[index].kind == .video, VideoTrimmer.canTrim(items[index].file) {
                    VideoTrimButton(item: $items[index])
                }
                #endif
                if items.contains(where: { $0.kind != .file }) { HDToggle(on: $hd) }
            } else {
                Spacer()
            }
        }
        .padding(.horizontal, Space.lg)
        .padding(.vertical, Space.sm)
    }

    @ViewBuilder
    private var stage: some View {
        if let index {
            switch items[index].kind {
            case .image: ImageEditorStage(item: $items[index], mode: $mode)
            case .video: VideoPlayer(player: AVPlayer(url: items[index].file)).id(items[index].file)
            case .file: FilePreviewCard(item: items[index])
            }
        }
    }

    private var footer: some View {
        VStack(spacing: Space.sm) {
            PreviewStrip(items: $items, selected: $selected) { addingMore = true }
            HStack(alignment: .bottom, spacing: Space.sm) {
                if let index {
                    TextField("Add a caption", text: $items[index].caption, prompt: Text("Add a caption").foregroundStyle(.white.opacity(0.6)), axis: .vertical)
                        .lineLimit(1...4)
                        .font(theme.level(.body))
                        .foregroundStyle(.white)
                        .padding(.horizontal, Space.lg)
                        .padding(.vertical, Space.sm)
                        .frame(minHeight: Size.touch)
                        .background(.white.opacity(0.15), in: RoundedRectangle(cornerRadius: Size.touch / 2, style: .continuous))
                        .accessibilityIdentifier("preview-caption")
                }
                Button(action: send) {
                    Image(systemName: "paperplane.fill")
                        .font(theme.level(.body, .semibold))
                        .foregroundStyle(theme.palette.onAction)
                        .frame(width: Size.touch, height: Size.touch)
                        .background(theme.palette.action, in: Circle())
                }
                .buttonStyle(.plain)
                .disabled(items.isEmpty)
                .keyboardShortcut(.return, modifiers: .command)
                .accessibilityLabel(String(localized: "Send \(items.count) items"))
                .accessibilityIdentifier("preview-send")
            }
        }
        .padding(.horizontal, Space.lg)
        .padding(.bottom, Space.md)
    }

    /// The preview closes at once; the items are prepared and queued behind it.
    private func send() {
        MediaQueue.shared.send(items, hd: hd, to: roomId, replyTo: replyTo, session: session)
        dismiss()
    }

    private func addPicked() async {
        guard !more.isEmpty else { return }
        let picked = more
        more = []
        for photo in picked {
            if let file = try? await photo.loadTransferable(type: PickedFile.self) { items.append(file.item) }
        }
        selected = items.last?.id ?? selected
    }
}

/// The HD switch: larger photos and videos, which take longer to send.
private struct HDToggle: View {
    @Environment(\.theme) private var theme
    @Binding var on: Bool

    var body: some View {
        Button { on.toggle() } label: {
            Text(verbatim: "HD")
                .font(theme.level(.secondary, .bold))
                .foregroundStyle(on ? theme.palette.onAction : .white)
                .frame(width: Size.touch, height: Size.touch)
                .background(on ? AnyShapeStyle(theme.palette.action) : AnyShapeStyle(.white.opacity(0.15)), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(on ? "HD on: sharper photos and videos, larger to send" : "HD off: standard quality, quicker to send")
        .accessibilityIdentifier("preview-hd")
    }
}

/// A document in the preview: its icon, name and size.
private struct FilePreviewCard: View {
    @Environment(\.theme) private var theme
    let item: MediaItem

    var body: some View {
        VStack(spacing: Space.md) {
            Image(systemName: "doc").font(theme.level(.display)).imageScale(.large).foregroundStyle(.white)
            Text(item.name).font(theme.level(.heading)).foregroundStyle(.white).lineLimit(2).truncationMode(.middle)
            if let size = try? item.file.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                Text(MediaFormat.size(UInt64(size))).font(theme.level(.meta)).foregroundStyle(.white.opacity(0.7))
            }
        }
        .padding(Space.xxl)
    }
}
