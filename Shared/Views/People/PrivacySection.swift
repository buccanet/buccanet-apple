import SwiftUI

/// What this device tells the rooms: that the person types, how far it read, and whether it is
/// around, each reciprocal so a person who keeps its read positions sees no one else's ticks turn
/// blue, and whether this device opens the links the person writes to preview them.
struct PrivacySection: View {
    @Environment(Session.self) private var session
    @State private var privacy: Privacy?
    @AppStorage(LinkPreviews.settingKey) private var linkPreviews = false

    var body: some View {
        Section {
            if let privacy {
                toggle("Read receipts", \.shareRead, privacy, identifier: "privacy-read")
                toggle("Typing", \.shareTyping, privacy, identifier: "privacy-typing")
                toggle("Online status", \.sharePresence, privacy, identifier: "privacy-presence")
            }
            Toggle("Link previews", isOn: $linkPreviews).accessibilityIdentifier("privacy-link-previews")
        } header: {
            SectionTitle("Privacy")
        } footer: {
            SectionFooter("Each works both ways: turn read receipts off and you no longer see when others read your messages. With link previews on, this device opens the first link of a text you write to show its title and picture; the others read the preview from your message.")
        }
        .themedRows()
        .task { privacy = await session.privacy() }
    }

    private func toggle(
        _ title: LocalizedStringKey, _ key: WritableKeyPath<Privacy, Bool>, _ current: Privacy, identifier: String
    ) -> some View {
        Toggle(title, isOn: Binding(
            get: { current[keyPath: key] },
            set: { on in
                var next = current
                next[keyPath: key] = on
                privacy = next
                Task { await session.setPrivacy(next) }
            }
        ))
        .accessibilityIdentifier(identifier)
    }
}
