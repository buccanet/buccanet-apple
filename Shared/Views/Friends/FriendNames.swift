import Foundation

/// What the add field holds: a contact link, whose card travels in its fragment, or a friend name
/// such as `@funnyMonkey`, which the core reads in any case, with or without `@`.
enum FriendTarget: Equatable {
    case link(String)
    case name(String)

    init?(_ input: String) {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return nil }
        self = Self.isContactLink(text) ? .link(text) : .name(text)
    }

    static func isContactLink(_ text: String) -> Bool {
        text.contains("/contact#")
    }
}

enum FriendNames {
    /// When a friend name expires, from the RFC 3339 time the core returns, with or without fractions of a second.
    static func expiry(_ expiresAt: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: expiresAt) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: expiresAt)
    }

    /// The time a friend name has left, as `9:41`, or nil once it expired.
    static func timeLeft(until expiry: Date, now: Date) -> String? {
        let seconds = Int(expiry.timeIntervalSince(now).rounded(.down))
        guard seconds > 0 else { return nil }
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    /// The line the share sheet sends with the name, telling the friend what to do with it.
    static func shareText(_ name: String) -> String {
        String(localized: "Add me on Buccanet with the name \(name) within 10 minutes.")
    }
}
