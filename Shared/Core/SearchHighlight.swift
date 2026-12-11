import SwiftUI

/// A search hit's text with the words that matched set apart. The core gives each match in UTF-16
/// code units of the text it searched, so the offsets are read on the text's UTF-16 view and
/// mapped to the characters shown; a range that falls outside the text, or inside a character, is
/// skipped.
enum SearchHighlight {
    static func attributed(_ text: String, ranges: [TextRange], highlight: Color) -> AttributedString {
        var attributed = AttributedString(text)
        for range in ranges {
            guard let span = span(range, in: text), let lower = AttributedString.Index(span.lowerBound, within: attributed),
                  let upper = AttributedString.Index(span.upperBound, within: attributed) else { continue }
            attributed[lower..<upper].backgroundColor = highlight
            attributed[lower..<upper].inlinePresentationIntent = .stronglyEmphasized
        }
        return attributed
    }

    /// The characters of a UTF-16 range, or nil when it does not fall on character boundaries.
    static func span(_ range: TextRange, in text: String) -> Range<String.Index>? {
        let utf16 = text.utf16
        guard range.start < range.end, Int(range.end) <= utf16.count else { return nil }
        let lower = utf16.index(utf16.startIndex, offsetBy: Int(range.start))
        let upper = utf16.index(utf16.startIndex, offsetBy: Int(range.end))
        guard let start = lower.samePosition(in: text), let end = upper.samePosition(in: text) else { return nil }
        return start..<end
    }

    /// A long text cut around its first match, so the match shows on a one or two line row.
    static func excerpt(_ text: String, ranges: [TextRange], lead: Int = 24) -> (text: String, ranges: [TextRange]) {
        // Each line break becomes a space of the same UTF-16 length, so the ranges still hold.
        var scalars = String.UnicodeScalarView()
        scalars.append(contentsOf: text.unicodeScalars.map { Character($0).isNewline ? " " : $0 })
        let flat = String(scalars)
        guard let first = ranges.map(\.start).min(), Int(first) > lead else {
            return (flat, ranges)
        }
        let utf16 = flat.utf16
        var cut = utf16.index(utf16.startIndex, offsetBy: Int(first) - lead)
        while cut.samePosition(in: flat) == nil { cut = utf16.index(after: cut) }
        let dropped = UInt32(utf16.distance(from: utf16.startIndex, to: cut))
        let shifted = ranges.compactMap { range in
            range.start >= dropped ? TextRange(start: range.start - dropped + 1, end: range.end - dropped + 1) : nil
        }
        return ("…" + String(flat[cut...]), shifted)
    }
}
