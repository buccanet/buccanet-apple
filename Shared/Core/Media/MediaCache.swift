import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Decoded attachment images, kept while memory allows, so a bubble that scrolls back into view
/// draws at once. Decoding runs off the main actor, at the size the screen needs.
final class MediaCache: @unchecked Sendable {
    static let shared = MediaCache()

    private final class Entry {
        let image: CGImage
        init(_ image: CGImage) { self.image = image }
    }

    private let images = NSCache<NSString, Entry>()

    private init() {
        images.countLimit = 300
        // Decoded pixels, counted in bytes: 64 MB at most, the oldest let go first.
        images.totalCostLimit = 64 * 1024 * 1024
    }

    func image(_ key: String) -> CGImage? {
        images.object(forKey: key as NSString)?.image
    }

    func keep(_ image: CGImage, as key: String) {
        images.setObject(Entry(image), forKey: key as NSString, cost: image.bytesPerRow * image.height)
    }

    /// Decodes bytes at most `longestSide` pixels on their longest side, upright.
    static func decode(_ data: Data, longestSide: Int) async -> CGImage? {
        await Task.detached(priority: .userInitiated) {
            ImagePreparation.decode(data, longestSide: longestSide)
        }.value
    }

    /// A file of an attachment's bytes in the temporary folder, for the players, Quick Look and
    /// sharing, which read files. The file is named after the attachment, so it is written once.
    static func file(for attachment: AttachmentView, bytes: Data) throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("attachments", isDirectory: true)
            .appendingPathComponent(attachment.id, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let name = attachment.name ?? "\(attachment.id).\(fileExtension(attachment.mime))"
        let file = folder.appendingPathComponent(name)
        if !FileManager.default.fileExists(atPath: file.path) { try bytes.write(to: file) }
        return file
    }

    private static func fileExtension(_ mime: String) -> String {
        UTType(mimeType: mime)?.preferredFilenameExtension ?? "bin"
    }
}
