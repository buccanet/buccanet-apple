import Foundation
import Observation

/// Voice messages recorded and left unsent, one per room, kept on disk beside the media until
/// they are sent or deleted: the recording, its length and its levels. Drafts older than 30 days
/// are dropped when the app starts. The room list reads each draft's length.
@MainActor
@Observable
final class VoiceDrafts {
    static let shared = VoiceDrafts()

    struct Draft {
        let file: URL
        let duration: Duration
        let levels: [Float]
    }

    /// The length of each room's voice draft, by room id.
    private(set) var durations: [String: Duration] = [:]

    /// How long an unsent recording stays.
    static let kept: TimeInterval = 30 * 24 * 3600

    private struct Saved: Codable {
        let durationMs: Int64
        let levels: [Float]
    }

    /// Where the drafts live: beside the media, or a folder of its own for a test.
    private let place: URL?

    init(folder: URL? = nil) {
        place = folder
        load()
    }

    func draft(_ roomId: String) -> Draft? {
        guard let folder,
              let data = try? Data(contentsOf: Self.info(roomId, in: folder)),
              let saved = try? JSONDecoder().decode(Saved.self, from: data) else { return nil }
        let file = Self.audio(roomId, in: folder)
        guard FileManager.default.fileExists(atPath: file.path) else { return nil }
        return Draft(file: file, duration: .milliseconds(saved.durationMs), levels: saved.levels)
    }

    /// Keeps a recording as the room's draft, moving its file beside the media.
    func save(_ roomId: String, file: URL, duration: Duration, levels: [Float]) {
        guard let folder else { return }
        let target = Self.audio(roomId, in: folder)
        if file != target {
            try? FileManager.default.removeItem(at: target)
            guard (try? FileManager.default.moveItem(at: file, to: target)) != nil else { return }
        }
        let saved = Saved(durationMs: Int64(duration.timeInterval * 1000), levels: levels)
        guard let data = try? JSONEncoder().encode(saved), (try? data.write(to: Self.info(roomId, in: folder))) != nil else { return }
        durations[roomId] = duration
    }

    /// The draft was sent or deleted: its files go.
    func remove(_ roomId: String) {
        durations[roomId] = nil
        guard let folder else { return }
        try? FileManager.default.removeItem(at: Self.audio(roomId, in: folder))
        try? FileManager.default.removeItem(at: Self.info(roomId, in: folder))
    }

    /// Reads the drafts on disk and drops the ones past their time.
    private func load() {
        guard let folder,
              let names = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey]) else { return }
        for info in names where info.pathExtension == "json" {
            let roomId = info.deletingPathExtension().lastPathComponent
            let modified = (try? info.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            if Date.now.timeIntervalSince(modified) > Self.kept {
                remove(roomId)
            } else if let draft = draft(roomId) {
                durations[roomId] = draft.duration
            }
        }
    }

    private var folder: URL? {
        guard let folder = place ?? (try? MediaFolder.url())?.appendingPathComponent("VoiceDrafts", isDirectory: true) else { return nil }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    private static func audio(_ roomId: String, in folder: URL) -> URL {
        folder.appendingPathComponent("\(roomId).m4a")
    }

    private static func info(_ roomId: String, in folder: URL) -> URL {
        folder.appendingPathComponent("\(roomId).json")
    }
}
