import CoreGraphics
import Foundation
import ImageIO
import Observation

/// Profile photos decoded once per id, from the disk cache when it holds them and from the core
/// otherwise. An id is the SHA-256 of its image, so a decoded photo never goes stale; a new photo
/// arrives under a new id.
@MainActor
@Observable
final class PhotoStore {
    private var images: [String: CGImage] = [:]
    @ObservationIgnored private var loading: Set<String> = []
    /// Reads a photo's bytes from the core; set while a device is open.
    @ObservationIgnored var source: (@Sendable (String) async -> Data?)?
    @ObservationIgnored var disk = PhotoDiskCache.shared

    func image(_ id: String) -> CGImage? {
        images[id]
    }

    /// Reads and decodes a photo the store does not hold yet. An id the device does not hold stays
    /// absent, and the avatar keeps its initials or its mark.
    func load(_ id: String) async {
        guard images[id] == nil, !loading.contains(id) else { return }
        loading.insert(id)
        defer { loading.remove(id) }
        let disk = disk
        if let data = await Task.detached(operation: { disk.read(id) }).value, let image = Self.decode(data) {
            images[id] = image
            return
        }
        guard let source, let data = await source(id), let image = Self.decode(data) else { return }
        images[id] = image
        Task.detached { disk.write(data, as: id) }
    }

    func reset() {
        images = [:]
        loading = []
        source = nil
    }

    nonisolated private static func decode(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}
