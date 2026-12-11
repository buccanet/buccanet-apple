import SwiftUI

/// How a message's text reads, the same on every platform: `*bold*`, `_italic_`, `~strike~` and
/// `` `code` `` lose their markers and take their style, names the text mentions stand out and
/// open the member, and addresses become links. A marker counts only where a word starts or ends,
/// so `snake_case`, `2*3*4` or a lone `*` stay as written, and code keeps its content literal.
enum MessageFormatting {
    /// A member the text names: what follows the `@`, and the device it opens.
    struct Mention {
        let name: String
        let deviceId: String
    }

    /// The scheme of the links a mention opens inside the app: `buccanet://member/<device>`.
    static let memberScheme = "buccanet"

    static func attributed(_ text: String, mentions: [Mention] = [], everyone: Bool = false, highlight: Color? = nil) -> AttributedString {
        var result = styled(Array(text), intent: [])
        let plain = String(result.characters)
        for (range, url) in MessageLinks.links(in: plain) {
            guard let span = span(range, in: plain, of: result) else { continue }
            result[span].link = url
            result[span].underlineStyle = .single
        }
        for mention in mentions {
            mark("@" + mention.name, in: &result, url: URL(string: "\(memberScheme)://member/\(mention.deviceId)"), highlight: highlight)
        }
        if everyone {
            for word in ["@all", "@everyone"] { mark(word, in: &result, url: nil, highlight: highlight) }
        }
        return result
    }

    /// The styles alone, for an excerpt in a quote or a bar: its addresses stay plain text there.
    static func excerpt(_ text: String) -> AttributedString {
        var styled = styled(Array(text), intent: [])
        styled.link = nil
        return styled
    }

    /// The device id a mention link opens, or nil for any other link.
    static func member(in url: URL) -> String? {
        guard url.scheme == memberScheme, url.host() == "member" else { return nil }
        return url.pathComponents.dropFirst().first
    }

    // MARK: Markers

    private static let markers: [Character: InlinePresentationIntent] = [
        "*": .stronglyEmphasized, "_": .emphasized, "~": .strikethrough, "`": .code,
    ]

    private static func styled(_ chars: [Character], intent: InlinePresentationIntent) -> AttributedString {
        var out = AttributedString()
        var plain = ""
        var index = 0
        func flush() {
            guard !plain.isEmpty else { return }
            var piece = AttributedString(plain)
            if !intent.isEmpty { piece.inlinePresentationIntent = intent }
            out += piece
            plain = ""
        }
        while index < chars.count {
            let char = chars[index]
            if let style = markers[char], let close = closing(chars, from: index) {
                flush()
                let inner = Array(chars[(index + 1)..<close])
                if char == "`" {
                    var code = AttributedString(String(inner))
                    code.inlinePresentationIntent = intent.union(style)
                    code.font = .system(.body, design: .monospaced)
                    out += code
                } else {
                    out += styled(inner, intent: intent.union(style))
                }
                index = close + 1
            } else {
                plain.append(char)
                index += 1
            }
        }
        flush()
        return out
    }

    /// Where the marker at `open` closes on the same line, when it opens a span at all: after a
    /// word's start, before a non blank, and closing before a word's end.
    private static func closing(_ chars: [Character], from open: Int) -> Int? {
        let marker = chars[open]
        guard bounds(chars, open - 1), open + 1 < chars.count, !chars[open + 1].isWhitespace, chars[open + 1] != marker else { return nil }
        var index = open + 2
        while index < chars.count, !chars[index].isNewline {
            if chars[index] == marker, !chars[index - 1].isWhitespace, bounds(chars, index + 1) { return index }
            index += 1
        }
        return nil
    }

    /// True at the edge of the text, by a blank, or by punctuation.
    private static func bounds(_ chars: [Character], _ index: Int) -> Bool {
        guard chars.indices.contains(index) else { return true }
        let char = chars[index]
        return char.isWhitespace || (char.isPunctuation && markers[char] == nil) || char.isSymbol
    }

    // MARK: Mentions

    private static func mark(_ needle: String, in result: inout AttributedString, url: URL?, highlight: Color?) {
        let plain = String(result.characters)
        var searchFrom = plain.startIndex
        while let found = plain.range(of: needle, options: [.caseInsensitive, .diacriticInsensitive], range: searchFrom..<plain.endIndex) {
            searchFrom = found.upperBound
            let next = found.upperBound < plain.endIndex ? plain[found.upperBound] : " "
            guard !next.isLetter && !next.isNumber, let span = span(found, in: plain, of: result) else { continue }
            result[span].inlinePresentationIntent = .stronglyEmphasized
            result[span].underlineStyle = nil
            if let url { result[span].link = url }
            if let highlight { result[span].backgroundColor = highlight }
        }
    }

    private static func span(_ range: Range<String.Index>, in plain: String, of attributed: AttributedString) -> Range<AttributedString.Index>? {
        let start = plain.distance(from: plain.startIndex, to: range.lowerBound)
        let length = plain.distance(from: range.lowerBound, to: range.upperBound)
        let lower = attributed.characters.index(attributed.startIndex, offsetBy: start)
        let upper = attributed.characters.index(lower, offsetBy: length)
        return lower..<upper
    }
}
