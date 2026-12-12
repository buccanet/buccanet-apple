import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// The composer's attachment button: a menu of Gallery, Camera on the iPhone, Document, Contact,
/// Poll and Event. What the person picks opens the preview, where nothing leaves before Send.
struct AttachmentButton: View {
    @Environment(\.theme) private var theme
    /// The conversation's preview, which takes what is picked here as it takes what is dropped.
    @Environment(\.offerMedia) private var offerMedia
    let compose: (ComposeKind) -> Void
    @State private var picking: Picker?
    @State private var photos: [PhotosPickerItem] = []

    private enum Picker: Identifiable {
        case gallery, camera, document
        var id: Self { self }
    }

    var body: some View {
        Menu {
            Button("Photos and videos", systemImage: "photo.on.rectangle") { picking = .gallery }
                .accessibilityIdentifier("attach-gallery")
            #if os(iOS)
            if CameraPicker.available {
                Button("Camera", systemImage: "camera") { picking = .camera }
                    .accessibilityIdentifier("attach-camera")
            }
            #endif
            Button("Document", systemImage: "doc") { picking = .document }
                .accessibilityIdentifier("attach-document")
            Button("Contact", systemImage: "person.crop.circle") { compose(.contact) }
                .accessibilityIdentifier("attach-contact")
            Divider()
            Button("Poll", systemImage: "chart.bar.xaxis") { compose(.poll) }
                .accessibilityIdentifier("attach-poll")
            Button("Event", systemImage: "calendar") { compose(.event) }
                .accessibilityIdentifier("attach-event")
        } label: {
            Image(systemName: "plus")
                .font(theme.level(.body, .semibold))
                .foregroundStyle(theme.palette.ink)
                .frame(width: Size.touch, height: Size.touch)
                .background(theme.terminal ? Color.clear : theme.palette.quietFill, in: circle)
                .overlay { if theme.terminal { circle.strokeBorder(theme.palette.action, lineWidth: 1) } }
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("Attach")
        .accessibilityIdentifier("composer-attach")
        .photosPicker(
            isPresented: binding(.gallery), selection: $photos, maxSelectionCount: 10, selectionBehavior: .ordered,
            matching: .any(of: [.images, .videos]), preferredItemEncoding: .compatible
        )
        .fileImporter(isPresented: binding(.document), allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            if case let .success(urls) = result { show(urls.compactMap { try? MediaItem.copying($0) }) }
        }
        #if os(iOS)
        .fullScreenCover(isPresented: binding(.camera)) {
            CameraPicker { item in show([item]) }.ignoresSafeArea()
        }
        #endif
        .onChange(of: photos) { Task { await loadPhotos() } }
    }

    private var circle: RoundedRectangle {
        RoundedRectangle(cornerRadius: theme.terminal ? Radius.terminal : Size.touch / 2, style: .continuous)
    }

    private func binding(_ picker: Picker) -> Binding<Bool> {
        Binding(get: { picking == picker }, set: { if !$0 { picking = nil } })
    }

    /// Copies the photos and videos picked, in the order the person numbered them.
    private func loadPhotos() async {
        guard !photos.isEmpty else { return }
        let picked = photos
        photos = []
        var items: [MediaItem] = []
        for photo in picked {
            if let file = try? await photo.loadTransferable(type: PickedFile.self) { items.append(file.item) }
        }
        show(items)
    }

    /// Opens the preview once the picker has closed: a full screen cover presented while the
    /// library or the camera is still sliding away is laid out without the screen's safe area.
    private func show(_ items: [MediaItem]) {
        guard !items.isEmpty else { return }
        Task {
            try? await Task.sleep(for: Self.pickerClosing)
            offerMedia?(items)
        }
    }

    /// How long the system takes to close a picker.
    private static let pickerClosing = Duration.milliseconds(500)
}

/// The items one preview opens with.
struct MediaBatch: Identifiable {
    let id = UUID()
    var items: [MediaItem]
}

/// A photo or a video from the library. The file the system hands over lasts only while it is
/// received, so it is copied at once.
struct PickedFile: Transferable {
    let item: MediaItem

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { received in PickedFile(item: try MediaItem.copying(received.file)) }
        FileRepresentation(importedContentType: .image) { received in PickedFile(item: try MediaItem.copying(received.file)) }
    }
}

/// The preview comes up full screen on the iPhone and as a sheet on the Mac.
struct MediaPreviewPresentation: ViewModifier {
    @Binding var batch: MediaBatch?
    let roomId: String
    let replyTo: String?

    func body(content: Content) -> some View {
        #if os(iOS)
        content.fullScreenCover(item: $batch) { batch in
            MediaPreview(items: batch.items, roomId: roomId, replyTo: replyTo).themed()
        }
        #else
        content.sheet(item: $batch) { batch in
            MediaPreview(items: batch.items, roomId: roomId, replyTo: replyTo).themed().frame(minWidth: 760, minHeight: 620)
        }
        #endif
    }
}
