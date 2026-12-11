import Foundation
import LinkPresentation
import UniformTypeIdentifiers

/// Previews of the first link of a text, made on the sending device with the system's
/// LinkPresentation once the person allowed it in Privacy: the page's title, its site, and a
/// picture of 8 KB at most. The other members read the preview from the message and never fetch
/// the page themselves.
enum LinkPreviews {
    /// The UserDefaults key of the person's choice, off until they turn it on.
    static let settingKey = "linkPreviews"

    static var allowed: Bool { UserDefaults.standard.bool(forKey: settingKey) }

    /// The first web address of a text, as the person wrote it.
    static func firstLink(in text: String) -> URL? {
        MessageLinks.links(in: text).map(\.1).first { $0.scheme == "http" || $0.scheme == "https" }
    }

    /// Fetches the page's metadata; nil when the page gives nothing worth showing.
    static func fetch(_ url: URL) async -> LinkPreview? {
        let provider = LPMetadataProvider()
        provider.timeout = 8
        guard let metadata = try? await provider.startFetchingMetadata(for: url) else { return nil }
        let thumbnail = await picture(from: metadata.imageProvider ?? metadata.iconProvider)
        guard metadata.title != nil || !thumbnail.isEmpty else { return nil }
        return LinkPreview(url: url.absoluteString, title: metadata.title, description: url.host(), thumbnail: thumbnail)
    }

    /// How long the page's picture may take before the preview goes without it.
    private static let pictureWait = Duration.seconds(4)

    /// The page's picture, decoded small and cut to the 8 KB the core carries; none when it does
    /// not come in time.
    private static func picture(from provider: NSItemProvider?) async -> Data {
        guard let provider, provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) else { return Data() }
        let source = PictureSource(provider: provider)
        let data = await withTaskGroup(of: Data?.self) { group in
            group.addTask { await source.load() }
            group.addTask { try? await Task.sleep(for: pictureWait); return nil }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
        guard let data, let image = ImagePreparation.decode(data, longestSide: 320) else { return Data() }
        return ImagePreparation.thumbnail(of: image) ?? Data()
    }

}

/// The item provider of a page's picture, handed to the task that loads it. NSItemProvider
/// loads from any thread, which Foundation documents, though the type is not marked Sendable.
private struct PictureSource: @unchecked Sendable {
    let provider: NSItemProvider

    func load() async -> Data? {
        await withCheckedContinuation { done in
            _ = provider.loadDataRepresentation(for: .image) { data, _ in done.resume(returning: data) }
        }
    }
}
