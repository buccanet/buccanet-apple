import Foundation

/// Profile photos kept on disk by id, so a photo shows at once on the next launch while the core
/// is still opening. An id is the SHA-256 of its image, so a file never goes stale; past `limit`
/// bytes the photos read longest ago go first.
struct PhotoDiskCache: Sendable {
    let folder: URL
    let limit: Int

    static let shared = PhotoDiskCache(
        folder: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("Photos", isDirectory: true),
        limit: 20 * 1024 * 1024
    )

    func read(_ id: String) -> Data? {
        guard let file = file(id), let data = try? Data(contentsOf: file) else { return nil }
        // Reading counts as use, so a photo on screen stays when room is made.
        try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: file.path)
        return data
    }

    func write(_ data: Data, as id: String) {
        guard let file = file(id) else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: file, options: .atomic)
        trim()
    }

    /// A file name only for an id made of hex digits, as the core makes them.
    private func file(_ id: String) -> URL? {
        guard !id.isEmpty, id.count <= 128, id.allSatisfy(\.isHexDigit) else { return nil }
        return folder.appendingPathComponent(id)
    }

    private func trim() {
        let keys: [URLResourceKey] = [.fileSizeKey, .contentModificationDateKey]
        guard let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys) else { return }
        let entries = files.compactMap { url -> (URL, Int, Date)? in
            guard let values = try? url.resourceValues(forKeys: Set(keys)) else { return nil }
            return (url, values.fileSize ?? 0, values.contentModificationDate ?? .distantPast)
        }
        var total = entries.reduce(0) { $0 + $1.1 }
        for entry in entries.sorted(by: { $0.2 < $1.2 }) where total > limit {
            try? FileManager.default.removeItem(at: entry.0)
            total -= entry.1
        }
    }
}
