#if os(macOS)
import AppKit
import UniformTypeIdentifiers

/// The Mac composer's text view, which also takes pasted files and images: they open the
/// attachment preview, and text pastes as text.
final class PastingTextView: NSTextView {
    var offerMedia: OfferMedia?

    private static let mediaTypes: [NSPasteboard.PasteboardType] = [.fileURL, .png, .tiff, NSPasteboard.PasteboardType(UTType.jpeg.identifier)]

    override var readablePasteboardTypes: [NSPasteboard.PasteboardType] {
        super.readablePasteboardTypes + (offerMedia == nil ? [] : Self.mediaTypes)
    }

    /// Files or an image on the clipboard go to the preview; anything else pastes as text.
    override func paste(_ sender: Any?) {
        let items = offerMedia == nil ? [] : Self.items(from: .general)
        guard let offerMedia, !items.isEmpty else {
            super.paste(sender)
            return
        }
        offerMedia(items)
    }

    /// Files copied in the Finder come as their URLs; a copied image as its bytes.
    private static func items(from board: NSPasteboard) -> [MediaItem] {
        if let urls = board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !urls.isEmpty {
            return urls.compactMap { try? MediaItem.copying($0) }
        }
        if let png = board.data(forType: .png) {
            return [(try? MediaItem.keeping(png, type: .png, name: String(localized: "Image")))].compactMap { $0 }
        }
        if let tiff = board.data(forType: .tiff), let image = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
            return [(try? MediaItem.keeping(image, type: .png, name: String(localized: "Image")))].compactMap { $0 }
        }
        return []
    }
}
#endif
