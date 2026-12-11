import Foundation

/// The emoji a reaction can use: the six quick ones, and the full set by category for the picker,
/// each with its Unicode name to search by. The set is read from the system's Unicode tables, so
/// it follows the emoji the device can draw.
enum EmojiCatalog {
    /// The quick reactions, in the order the bar shows them; a double tap uses the first.
    static let quick = ["👍", "❤️", "😂", "😮", "😢", "🙏"]

    struct Emoji: Identifiable, Hashable {
        let glyph: String
        let name: String
        var id: String { glyph }
    }

    struct Category: Identifiable {
        let id: String
        let title: LocalizedStringResource
        let symbol: String
        let emoji: [Emoji]
    }

    /// The Unicode ranges each category draws from, in the order the picker shows them.
    private static let ranges: [(id: String, title: LocalizedStringResource, symbol: String, ranges: [ClosedRange<UInt32>])] = [
        ("smileys", "Smileys", "face.smiling", [0x1F600...0x1F64F, 0x1F910...0x1F92F, 0x1F970...0x1F97F, 0x1FAE0...0x1FAEF]),
        ("people", "People", "hand.wave", [0x1F440...0x1F4AF, 0x1F930...0x1F93F, 0x1F9B0...0x1F9FF, 0x1FAF0...0x1FAFF]),
        ("nature", "Animals and nature", "leaf", [0x1F300...0x1F343, 0x1F400...0x1F43F, 0x1F980...0x1F9AF, 0x1FAB0...0x1FABF]),
        ("food", "Food and drink", "fork.knife", [0x1F344...0x1F37F, 0x1F950...0x1F96F, 0x1FAD0...0x1FADF]),
        ("activity", "Activities", "figure.run", [0x1F380...0x1F3FF, 0x1F940...0x1F94F]),
        ("travel", "Travel and places", "car", [0x1F680...0x1F6FF]),
        ("objects", "Objects and symbols", "lightbulb", [0x1F4B0...0x1F5FF, 0x2600...0x27BF, 0x1FA70...0x1FAAF]),
    ]

    /// Every category with the emoji the system draws as emoji, read once.
    static let categories: [Category] = ranges.map { entry in
        var seen = Set<String>()
        let emoji = entry.ranges.flatMap { $0 }.compactMap(emoji(at:)).filter { seen.insert($0.glyph).inserted }
        return Category(id: entry.id, title: entry.title, symbol: entry.symbol, emoji: emoji)
    }

    /// The emoji whose name holds every word of the query, in any case.
    static func search(_ query: String) -> [Emoji] {
        let words = query.lowercased().split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return [] }
        return categories.flatMap(\.emoji).filter { emoji in words.allSatisfy { emoji.name.contains($0) } }
    }

    private static func emoji(at value: UInt32) -> Emoji? {
        guard let scalar = Unicode.Scalar(value), scalar.properties.isEmojiPresentation, let name = scalar.properties.name else { return nil }
        return Emoji(glyph: String(scalar), name: name.lowercased())
    }
}
