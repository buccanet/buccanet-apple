import SwiftUI

/// The texts a room took with it when the person was removed: those still queued and the draft.
struct LostTexts: Equatable {
    let room: String
    let texts: [String]

    var sentence: String {
        texts.count == 1
            ? String(localized: "You're no longer in \(room). 1 message wasn't sent.")
            : String(localized: "You're no longer in \(room). \(texts.count) messages weren't sent.")
    }

    /// The texts as one block to paste elsewhere, one after another.
    var copied: String { texts.joined(separator: "\n\n") }
}

/// Above the room list until the person copies or dismisses it, so no text goes without a word.
struct LostTextsBanner: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme

    var body: some View {
        if let lost = session.lostTexts {
            HStack(alignment: .top, spacing: Space.md) {
                Image(systemName: "exclamationmark.bubble").foregroundStyle(theme.palette.error)
                Text(lost.sentence).font(theme.level(.secondary)).foregroundStyle(theme.palette.ink)
                Spacer(minLength: Space.sm)
                Button("Copy") {
                    Clipboard.copy(lost.copied)
                    session.lostTexts = nil
                    session.notice = String(localized: "Copied")
                }
                .accessibilityIdentifier("lost-copy")
                Button { session.lostTexts = nil } label: { Image(systemName: "xmark") }
                    .accessibilityLabel("Dismiss")
            }
            .font(theme.level(.secondary, .semibold))
            .buttonStyle(.plain)
            .foregroundStyle(theme.palette.tint)
            .padding(.horizontal, Space.lg)
            .padding(.vertical, Space.sm)
            .background(theme.palette.quietFill)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("lost-texts")
        }
    }
}
