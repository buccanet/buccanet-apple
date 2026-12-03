import CoreGraphics
import Foundation
import ImageIO
import Observation

/// Profile photos decoded once per id. An id is the SHA-256 of its image, so a decoded photo never
/// goes stale; a new photo arrives under a new id.
@MainActor
@Observable
final class PhotoStore {
    private var images: [String: CGImage] = [:]
    @ObservationIgnored private var loading: Set<String> = []
    /// Reads a photo's bytes from the core; set while a device is open.
    @ObservationIgnored var source: (@Sendable (String) async -> Data?)?

    func image(_ id: String) -> CGImage? {
        images[id]
    }

    /// Reads and decodes a photo the store does not hold yet. An id the device does not hold stays
    /// absent, and the avatar keeps its initials or its mark.
    func load(_ id: String) async {
        guard images[id] == nil, !loading.contains(id), let source else { return }
        loading.insert(id)
        defer { loading.remove(id) }
        guard let data = await source(id), let image = Self.decode(data) else { return }
        images[id] = image
    }

    func reset() {
        images = [:]
        loading = []
        source = nil
    }

    private static func decode(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}
