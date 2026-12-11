import Foundation
import Observation

/// Prepares picked media one batch at a time, after the preview closed, so the conversation and
/// its composer stay usable while large files are compressed, and two long videos never encode
/// at once. Each room counts what it still prepares, for the line above its composer.
@MainActor
@Observable
final class MediaQueue {
    static let shared = MediaQueue()

    /// Items still being prepared, by room.
    private(set) var preparing: [String: Int] = [:]
    @ObservationIgnored private var last: Task<Void, Never>?

    private init() {}

    func send(_ items: [MediaItem], hd: Bool, to roomId: String, replyTo: String?, session: Session) {
        preparing[roomId, default: 0] += items.count
        let previous = last
        last = Task {
            await previous?.value
            _ = await session.send(items, hd: hd, to: roomId, replyTo: replyTo)
            let left = (preparing[roomId] ?? 0) - items.count
            preparing[roomId] = left > 0 ? left : nil
        }
    }
}
