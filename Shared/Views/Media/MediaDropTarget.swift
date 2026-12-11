import SwiftUI
import UniformTypeIdentifiers

/// Hands picked items to the conversation's preview, from places other than the attachment menu:
/// files and images dropped on the Mac conversation, or pasted into its composer.
struct OfferMedia {
    let offer: @MainActor ([MediaItem]) -> Void

    @MainActor
    func callAsFunction(_ items: [MediaItem]) {
        offer(items)
    }
}

extension EnvironmentValues {
    @Entry var offerMedia: OfferMedia?
}

/// Makes a conversation take dropped files and images on the Mac and pasted ones in its composer,
/// opening the preview with them; a dragged file shows a frame around the conversation.
struct MediaDropTarget: ViewModifier {
    @Environment(\.theme) private var theme
    let roomId: String
    let replyTo: String?
    @State private var batch: MediaBatch?
    @State private var targeted = false

    func body(content: Content) -> some View {
        content
            .environment(\.offerMedia, OfferMedia { items in if !items.isEmpty { batch = MediaBatch(items: items) } })
            #if os(macOS)
            .onDrop(of: [.fileURL, .image], isTargeted: $targeted) { providers in
                Task { await take(providers) }
                return true
            }
            .overlay {
                if targeted {
                    RoundedRectangle(cornerRadius: Radius.card).strokeBorder(theme.palette.tint, lineWidth: 3).padding(Space.xs)
                        .allowsHitTesting(false)
                }
            }
            #endif
            .modifier(MediaPreviewPresentation(batch: $batch, roomId: roomId, replyTo: replyTo))
    }

    private func take(_ providers: [NSItemProvider]) async {
        var items: [MediaItem] = []
        for provider in providers {
            if let item = await MediaDropTarget.item(from: provider) { items.append(item) }
        }
        if !items.isEmpty { batch = MediaBatch(items: items) }
    }

    /// A dropped file is copied from where it lies; a dragged image, as from a browser, is kept
    /// from its bytes.
    static func item(from provider: NSItemProvider) async -> MediaItem? {
        if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            return await withCheckedContinuation { done in
                _ = provider.loadObject(ofClass: URL.self) { url, _ in done.resume(returning: url.flatMap { try? MediaItem.copying($0) }) }
            }
        }
        for type in [UTType.png, .jpeg, .heic, .image] where provider.hasItemConformingToTypeIdentifier(type.identifier) {
            return await withCheckedContinuation { done in
                provider.loadDataRepresentation(forTypeIdentifier: type.identifier) { data, _ in
                    let kept = data.flatMap { try? MediaItem.keeping($0, type: type == .image ? .png : type, name: String(localized: "Image")) }
                    done.resume(returning: kept)
                }
            }
        }
        return nil
    }
}
