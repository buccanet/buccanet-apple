import Foundation

/// The emoji the person reacted with lately and often, first in the picker. Each use counts, and
/// older uses weigh less, halving every week; the glyph is kept as used, skin tone included.
enum RecentEmoji {
    struct Use: Codable, Equatable {
        var score: Double
        var at: Double
    }

    static let shown = 16
    private static let key = "recentEmoji"
    private static let halfLife: Double = 7 * 24 * 3600

    /// The emoji used most, recent uses counting more, best first.
    static func ranked(_ uses: [String: Use], now: Date = .now) -> [String] {
        let scored: [(emoji: String, weight: Double)] = uses.map { ($0.key, decayed($0.value, now: now)) }
        let best = scored.sorted { left, right in
            left.weight == right.weight ? left.emoji < right.emoji : left.weight > right.weight
        }
        return best.prefix(shown).map(\.emoji)
    }

    /// The uses with one more of `emoji` at `now`.
    static func adding(_ emoji: String, to uses: [String: Use], now: Date = .now) -> [String: Use] {
        var next = uses
        let before = uses[emoji].map { decayed($0, now: now) } ?? 0
        next[emoji] = Use(score: before + 1, at: now.timeIntervalSince1970)
        // Only the best few dozen are worth keeping.
        if next.count > shown * 4 {
            let kept = Set(ranked(next, now: now).prefix(shown * 2))
            next = next.filter { kept.contains($0.key) }
        }
        return next
    }

    private static func decayed(_ use: Use, now: Date) -> Double {
        use.score * pow(0.5, (now.timeIntervalSince1970 - use.at) / halfLife)
    }

    // MARK: Stored on this device

    static var stored: [String: Use] {
        guard let data = UserDefaults.standard.data(forKey: key) else { return [:] }
        return (try? JSONDecoder().decode([String: Use].self, from: data)) ?? [:]
    }

    static func record(_ emoji: String) {
        let next = adding(emoji, to: stored)
        if let data = try? JSONEncoder().encode(next) { UserDefaults.standard.set(data, forKey: key) }
    }
}
