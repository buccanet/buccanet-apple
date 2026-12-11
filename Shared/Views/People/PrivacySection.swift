import SwiftUI

/// What this device tells the rooms: that the person types, how far it read, and whether it is
/// around. Each is reciprocal: a person who keeps its read positions sees no one else's ticks turn blue.
struct PrivacySection: View {
    @Environment(Session.self) private var session
    @State private var privacy: Privacy?

    var body: some View {
        Section {
            if let privacy {
                toggle("Read receipts", \.shareRead, privacy, identifier: "privacy-read")
                toggle("Typing", \.shareTyping, privacy, identifier: "privacy-typing")
                toggle("Online status", \.sharePresence, privacy, identifier: "privacy-presence")
            }
        } header: {
            SectionTitle("Privacy")
        } footer: {
            SectionFooter("Each works both ways: turn read receipts off and you no longer see when others read your messages.")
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
