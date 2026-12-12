import SwiftUI

/// The person's contacts with Add a friend as the main action: a direct chat or an invitation from
/// a contact opens at once. The persons blocked follow, each with Unblock.
struct ContactsView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    /// True in a sheet; as a tab of the iPhone the view has no Done.
    @Environment(\.isPresented) private var presented
    @Environment(\.theme) private var theme
    @State private var myLink: String?
    @State private var error: String?
    @State private var blocking: BlockTarget?
    @State private var reporting: ReportTarget?
    @State private var addingFriend = false

    var body: some View {
        NavigationStack {
            GroupedList {
                Section { addFriend }.themedRows()
                contactsSection
                BlockedSection { error = $0 }
                myLinkSection
                if let error { ErrorText(error).accessibilityIdentifier("contacts-error").themedRows() }
            }
            .themedList()
            .themedTitle("Contacts")
            .toolbar { ToolbarItem(placement: .confirmationAction) { if presented { Button("Done") { dismiss() } } } }
            .blockConfirmation($blocking) { person in
                run { try await session.block(person.personId, name: person.name) }
            }
            .sheet(item: $reporting) { ReportSheet(target: $0).themed() }
        }
        .noticeBar()
        .macSheet(width: 480, height: 600)
    }

    /// The main action. The iPhone opens Add a friend from a row with a chevron, the Mac from a push button.
    @ViewBuilder
    private var addFriend: some View {
        #if os(macOS)
        Button { addingFriend = true } label: { RowLabel("Add a friend", systemImage: "person.badge.plus") }
            .rowButton(prominent: true)
            .accessibilityIdentifier("add-friend")
            .navigationDestination(isPresented: $addingFriend) { AddFriendView { dismiss() } }
        #else
        NavigationLink { AddFriendView { dismiss() } } label: {
            Label("Add a friend", systemImage: "person.badge.plus")
                .font(theme.level(.body, .semibold))
                .foregroundStyle(theme.palette.tint)
        }
        .accessibilityIdentifier("add-friend")
        #endif
    }

    private var contactsSection: some View {
        Section {
            if session.contacts.isEmpty {
                Text("No contacts yet. Add a friend here, or add someone from People in a room.")
                    .font(theme.level(.body)).foregroundStyle(theme.palette.muted)
            }
            ForEach(session.contacts, id: \.personId) { contact in
                ContactRow(
                    contact: contact, message: { message(contact) }, remove: { remove(contact) },
                    block: { blocking = BlockTarget(personId: contact.personId, name: contact.name) },
                    report: { reporting = Reporting.target(contact) }
                )
            }
        } footer: {
            SectionFooter("A direct chat or an invitation from a contact opens at once.")
        }
        .themedRows()
    }

    private var myLinkSection: some View {
        Section {
            if let myLink {
                LinkCard(link: myLink, identifier: "my-contact-link", note: "Send it to someone so they can message you.")
            } else {
                Button(action: publish) { RowLabel("Copy my contact link") }
                    .rowButton()
                    .accessibilityIdentifier("copy-contact-link")
            }
        } header: {
            SectionTitle("Your contact link")
        }
        .themedRows()
    }

    private func run(_ action: @escaping () async throws -> Void) {
        Task {
            do { try await action(); error = nil } catch { self.error = ErrorWording.message(for: error) }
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
    let block: () -> Void
    let report: () -> Void

    var body: some View {
        HStack(spacing: Space.md) {
            Avatar(face: Face(contact), size: 40)
            VStack(alignment: .leading, spacing: Space.xs / 2) {
                HStack(spacing: Space.sm) {
                    Text(contact.name).font(theme.level(.body, .semibold)).foregroundStyle(theme.palette.ink).lineLimit(1)
                    if contact.kind == .agent { AiLabel() }
                }
                Text("\(contact.devices.count) devices")
                    .font(theme.level(.secondary)).foregroundStyle(theme.palette.muted)
            }
            Spacer(minLength: Space.sm)
            ActionButton(title: "Message", action: message)
                .fixedSize()
                .accessibilityIdentifier("message-contact")
            #if os(macOS)
            // A Mac form row has no swipe, so its actions wait behind the more button.
            PersonMenu(identifier: "contact-actions") { actions }
            #endif
        }
        .padding(.vertical, Space.xs / 2)
        .swipeActions {
            Button("Remove", role: .destructive, action: remove).accessibilityIdentifier("remove-contact")
            Button("Block", systemImage: "hand.raised", action: block).tint(theme.palette.outline).accessibilityIdentifier("swipe-block")
            Button("Report", systemImage: "exclamationmark.bubble", action: report).tint(theme.palette.muted)
                .accessibilityIdentifier("swipe-report")
        }
        .contextMenu { actions }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("contact")
    }

    @ViewBuilder
    private var actions: some View {
        Button("Remove contact", systemImage: "person.badge.minus", role: .destructive, action: remove)
            .accessibilityIdentifier("contact-remove")
        Button("Report…", systemImage: "exclamationmark.bubble", action: report)
            .accessibilityIdentifier("contact-report")
        Button("Block…", systemImage: "hand.raised", role: .destructive, action: block)
            .accessibilityIdentifier("contact-block")
    }
}
