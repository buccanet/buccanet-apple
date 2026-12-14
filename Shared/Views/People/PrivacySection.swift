import SwiftUI

/// What this device tells the rooms: that the person types and how far it read, each reciprocal
/// so a person who keeps its read positions sees no one else's ticks turn blue; who sees that it
/// is online and its photo; and whether this device opens the links the person writes to preview
/// them.
struct PrivacySection: View {
    @Environment(Session.self) private var session
    @State private var privacy: Privacy?
    @AppStorage(LinkPreviews.settingKey) private var linkPreviews = false

    var body: some View {
        Section {
            if let privacy {
                toggle("Read receipts", \.shareRead, privacy, identifier: "privacy-read")
                toggle("Typing", \.shareTyping, privacy, identifier: "privacy-typing")
            }
            Toggle("Link previews", isOn: $linkPreviews).accessibilityIdentifier("privacy-link-previews")
        } header: {
            SectionTitle("Privacy")
        } footer: {
            SectionFooter("Each works both ways: turn read receipts off and you no longer see when others read your messages. With link previews on, this device opens the first link of a text you write to show its title and picture; the others read the preview from your message.")
        }
        .themedRows()
        .task { privacy = await session.privacy() }
        if let privacy {
            audience("Online status", \.presence, privacy, identifier: "privacy-presence",
                     footer: "Who sees that you are online. My contacts means the rooms where everyone is your contact.")
            audience("Profile photo", \.photo, privacy, identifier: "privacy-photo",
                     footer: "Who receives your photo. With Nobody, others see your initials and drop the copy they had.")
        }
    }

    /// Who sees a part of the person: everyone in its rooms, its contacts, or nobody.
    private func audience(
        _ title: LocalizedStringResource, _ key: WritableKeyPath<Privacy, Audience>, _ current: Privacy,
        identifier: String, footer: LocalizedStringResource
    ) -> some View {
        Section {
            Picker(String(localized: title), selection: Binding(
                get: { current[keyPath: key] },
                set: { chosen in
                    var next = current
                    next[keyPath: key] = chosen
                    privacy = next
                    Task { await session.setPrivacy(next) }
                }
            )) {
                Text("Everyone").tag(Audience.everyone)
                Text("My contacts").tag(Audience.contacts)
                Text("Nobody").tag(Audience.nobody)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier(identifier)
        } header: {
            SectionTitle(title)
        } footer: {
            SectionFooter(footer)
        }
        .themedRows()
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
