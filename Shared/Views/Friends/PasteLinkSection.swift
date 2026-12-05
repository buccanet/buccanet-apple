import SwiftUI

/// Paste a link: the contact link a friend copied, for a Mac, which scans no code, and for an
/// iPhone whose camera can't scan one.
struct PasteLinkSection: View {
    @Environment(Session.self) private var session
    let adder: FriendAdder
    /// Why this section shows on an iPhone: it can't scan codes.
    var cannotScan = false
    @State private var link = ""

    var body: some View {
        Section {
            LinkField(title: "Contact link", text: $link, identifier: "contact-link-field", accepts: FriendTarget.isContactLink)
                .onSubmit(add)
            Button(action: add) { RowLabel("Add contact", busy: adder.busy) }
                .rowButton()
                .disabled(!FriendTarget.isContactLink(link) || adder.busy)
                .accessibilityIdentifier("add-contact")
        } header: {
            SectionTitle("Paste a link")
        } footer: {
            SectionFooter(footer)
        }
        .themedRows()
    }

    private var footer: String {
        #if os(macOS)
        "Paste the contact link your friend copied. On a phone, Buccanet scans their code instead."
        #else
        cannotScan
            ? "This device can't scan codes, so paste the contact link your friend copied."
            : "Or paste the contact link your friend copied."
        #endif
    }

    private func add() {
        guard FriendTarget.isContactLink(link) else { return }
        let target = FriendTarget.link(link.trimmingCharacters(in: .whitespacesAndNewlines))
        Task {
            if await adder.add(target, session: session) { link = "" }
        }
    }
}
