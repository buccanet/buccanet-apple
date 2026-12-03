import SwiftUI

/// The person's contacts: a direct chat or an invitation from a contact opens at once.
struct ContactsView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    @State private var link = ""
    @State private var myLink: String?
    @State private var error: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if session.contacts.isEmpty {
                        Text("No contact yet. Add someone from People in a room, or from a contact link.")
                            .font(theme.font(.body)).foregroundStyle(theme.palette.muted)
                    }
                    ForEach(session.contacts, id: \.personId) { contact in
                        ContactRow(contact: contact, message: { message(contact) }, remove: { remove(contact) })
                    }
                } footer: {
                    Text("A direct chat or an invitation from a contact opens at once.")
                        .font(theme.font(.footnote)).foregroundStyle(theme.palette.muted)
                }
                .themedRows()
                Section {
                    LinkField(title: "Contact link", text: $link, identifier: "contact-link-field", accepts: Self.isContactLink)
                    Button("Add contact", action: add)
                        .font(theme.font(.body, .semibold))
                        .disabled(!Self.isContactLink(link))
                        .accessibilityIdentifier("add-contact")
                } header: {
                    SectionTitle("Add from a contact link")
                }
                .themedRows()
                myLinkSection
                if let error { ErrorText(error).accessibilityIdentifier("contacts-error").themedRows() }
            }
            .themedList()
            .themedTitle("Contacts")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .macSheet(width: 480, height: 600)
    }

    private var myLinkSection: some View {
        Section {
            if let myLink {
                LinkCard(link: myLink, identifier: "my-contact-link", note: "Send it to someone so they can message you.")
            } else {
                Button("Copy my contact link", action: publish)
                    .font(theme.font(.body, .semibold))
                    .accessibilityIdentifier("copy-contact-link")
            }
        } header: {
            SectionTitle("Your contact link")
        }
        .themedRows()
    }

    static func isContactLink(_ text: String) -> Bool {
        text.contains("/contact#")
    }

    private func run(_ action: @escaping () async throws -> Void) {
        Task {
            do { try await action(); error = nil } catch { self.error = ErrorWording.message(for: error) }
        }
    }

    private func add() {
        run {
            try await session.addContact(link: link.trimmingCharacters(in: .whitespacesAndNewlines))
            link = ""
        }
    }

    private func publish() {
        run { myLink = try await session.contactLink() }
    }

    private func message(_ contact: Contact) {
        run {
            try await session.openDirect(contact.personId)
            dismiss()
        }
    }

    private func remove(_ contact: Contact) {
        run { try await session.removeContact(contact.personId) }
    }
}

private struct ContactRow: View {
    @Environment(\.theme) private var theme
    let contact: Contact
    let message: () -> Void
    let remove: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Avatar(face: Face(contact), size: 40)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(contact.name).font(theme.font(.body, .semibold)).foregroundStyle(theme.palette.ink).lineLimit(1)
                    if contact.kind == .agent { AiLabel() }
                }
                Text(contact.devices.count == 1 ? "1 device" : "\(contact.devices.count) devices")
                    .font(theme.font(.subheadline)).foregroundStyle(theme.palette.muted)
            }
            Spacer(minLength: 8)
            ActionButton(title: "Message", action: message)
                .accessibilityIdentifier("message-contact")
        }
        .padding(.vertical, 2)
        .swipeActions {
            Button("Remove", role: .destructive, action: remove).accessibilityIdentifier("remove-contact")
        }
        .contextMenu {
            Button("Remove contact", role: .destructive, action: remove)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("contact")
    }
}
