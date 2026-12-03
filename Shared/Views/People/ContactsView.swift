import SwiftUI

/// The person's contacts: a direct chat or an invitation from a contact opens at once.
struct ContactsView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var link = ""
    @State private var myLink: String?
    @State private var error: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if session.contacts.isEmpty {
                        Text("No contact yet. Add someone from People in a room, or from a contact link.").foregroundStyle(.secondary)
                    }
                    ForEach(session.contacts, id: \.personId) { contact in
                        ContactRow(contact: contact, message: { message(contact) }, remove: { remove(contact) })
                    }
                } footer: {
                    Text("A direct chat or an invitation from a contact opens at once.")
                }
                Section("Add from a contact link") {
                    LinkField(title: "Contact link", text: $link, identifier: "contact-link-field", accepts: Self.isContactLink)
                    Button("Add contact", action: add)
                        .disabled(!Self.isContactLink(link))
                        .accessibilityIdentifier("add-contact")
                }
                Section("Your contact link") {
                    if let myLink {
                        LinkCard(link: myLink, identifier: "my-contact-link", note: "Send it to someone so they can message you.")
                    } else {
                        Button("Copy my contact link", action: publish).accessibilityIdentifier("copy-contact-link")
                    }
                }
                if let error { Text(error).foregroundStyle(.red).accessibilityIdentifier("contacts-error") }
            }
            .navigationTitle("Contacts")
            .toolbar { ToolbarItem { Button("Done") { dismiss() } } }
        }
    }

    static func isContactLink(_ text: String) -> Bool {
        text.contains("/contact#")
    }

    private func run(_ action: @escaping () async throws -> Void) {
        Task {
            do { try await action(); error = nil } catch { self.error = error.localizedDescription }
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
    let contact: Contact
    let message: () -> Void
    let remove: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Avatar(name: contact.name, kind: contact.kind, size: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(contact.name).font(contact.kind == .agent ? .body.monospaced() : .body)
                Text(contact.devices.count == 1 ? "1 device" : "\(contact.devices.count) devices")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Remove", role: .destructive, action: remove)
                .buttonStyle(.borderless)
                .accessibilityIdentifier("remove-contact")
            Button("Message", action: message)
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("message-contact")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("contact")
    }
}
