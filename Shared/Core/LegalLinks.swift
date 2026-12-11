import Foundation

/// The Terms of Use and the Privacy Policy, which onboarding and the profile link to.
enum LegalLinks {
    static let terms = URL(string: "https://buccanet.com/terms")!
    static let privacy = URL(string: "https://buccanet.com/privacy")!

    /// The line under Start chatting, with the Terms of Use as a link.
    static var agreement: AttributedString {
        var line = AttributedString(localized: "By continuing you agree to the Terms of Use.")
        if let range = line.range(of: String(localized: "Terms of Use")) { line[range].link = terms }
        return line
    }
}
