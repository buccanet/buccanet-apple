import Foundation

/// The longest text a message carries, as the core counts it: in Unicode scalars, which Rust's
/// chars() counts. The composer stops there, so a text never fails at send for its length.
enum TextLimit {
    /// The core's limit, read from the bindings.
    static var max: Int { Int(textMaxChars()) }
    /// The last stretch before the limit, where the composer counts what is left.
    static let warning = 500

    /// The text cut at the limit on a whole character, and whether more than one character went:
    /// a paste or a dictation, which a note tells, where a key typed at the limit just stops.
    static func cap(_ text: String, max: Int = max) -> (text: String, cut: Bool) {
        let length = text.unicodeScalars.count
        guard length > max else { return (text, false) }
        var kept = 0
        var end = text.startIndex
        for character in text {
            let size = character.unicodeScalars.count
            guard kept + size <= max else { break }
            kept += size
            end = text.index(after: end)
        }
        return (String(text[..<end]), length - max > 1)
    }

    /// "15,620 / 16,000" within the last stretch, nothing before it.
    static func counter(_ text: String, max: Int = max) -> String? {
        let length = text.unicodeScalars.count
        guard length > max - warning else { return nil }
        return String(localized: "\(length.formatted()) / \(max.formatted())")
    }

    static var cutNotice: String {
        String(localized: "Text cut at \(max.formatted()) characters")
    }
}
