import SwiftUI

/// Finds the web addresses, email addresses and phone numbers in a message and makes them links.
/// The punctuation that ends a sentence stays outside the link, and links are underlined in the
/// text's own colour so they read on every bubble.
enum MessageLinks {
    private static let detector = try? NSDataDetector(
        types: NSTextCheckingResult.CheckingType.link.rawValue | NSTextCheckingResult.CheckingType.phoneNumber.rawValue
    )
    /// Characters a sentence puts after an address, which never end one.
    private static let trailing = CharacterSet(charactersIn: ".,;:!?…'\"»)]}")
    /// The bracket that opens each closing one.
    private static let pairs: [Character: Character] = [")": "(", "]": "[", "}": "{"]

    /// The text with each address found as a link.
    static func attributed(_ text: String) -> AttributedString {
        var attributed = AttributedString(text)
        for (range, url) in links(in: text) {
            guard let lower = AttributedString.Index(range.lowerBound, within: attributed),
                  let upper = AttributedString.Index(range.upperBound, within: attributed) else { continue }
            attributed[lower..<upper].link = url
            attributed[lower..<upper].underlineStyle = .single
        }
        return attributed
    }

    /// Each address found, with its range in the text and where it leads.
    static func links(in text: String) -> [(Range<String.Index>, URL)] {
        guard let detector else { return [] }
        let matches = detector.matches(in: text, range: NSRange(text.startIndex..., in: text))
        return matches.compactMap { match in
            guard let found = Range(match.range, in: text) else { return nil }
            let range = trimmed(found, in: text)
            guard !range.isEmpty else { return nil }
            return target(match, String(text[range])).map { (range, $0) }
        }
    }

    private static func target(_ match: NSTextCheckingResult, _ written: String) -> URL? {
        if match.resultType == .phoneNumber {
            let digits = written.filter { $0.isNumber || $0 == "+" }
            return URL(string: "tel:\(digits)")
        }
        guard let url = match.url else { return nil }
        // The detector reads a bare address as http; the trimmed text keeps what the person wrote.
        if url.scheme == "mailto" { return url }
        return URL(string: written.contains("://") ? written : "\(url.scheme ?? "https")://\(written)") ?? url
    }

    /// Drops the sentence punctuation a match took at its end, keeping a closing bracket the
    /// address itself opened, as in a Wikipedia address.
    private static func trimmed(_ range: Range<String.Index>, in text: String) -> Range<String.Index> {
        var upper = range.upperBound
        while upper > range.lowerBound {
            let last = text[text.index(before: upper)]
            guard last.unicodeScalars.allSatisfy(trailing.contains) else { break }
            let inside = text[range.lowerBound..<text.index(before: upper)]
            if let opening = pairs[last], inside.filter({ $0 == opening }).count > inside.filter({ $0 == last }).count { break }
            upper = text.index(before: upper)
        }
        return range.lowerBound..<upper
    }
}
