import SwiftUI

/// Picks one of the person's contacts to send into the room as a card.
struct ShareContactSheet: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    let room: RoomInfo
    @State private var query = ""
    @State private var sending = false

    private var contacts: [Contact] {
        let words = query.lowercased().split(separator: " ")
        return session.contacts.filter { contact in words.allSatisfy { contact.name.lowercased().contains($0) } }
    }

    var body: some View {
        NavigationStack {
            GroupedList {
                Section {
                    ForEach(contacts, id: \.personId) { contact in
                        Button { send(contact) } label: {
                            HStack(spacing: Space.md) {
                                Avatar(face: Face(contact), size: Size.avatarRow)
                                Text(verbatim: contact.name).font(theme.level(.body)).foregroundStyle(theme.palette.ink)
                                Spacer()
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(sending)
                        .accessibilityIdentifier("share-contact-row")
                    }
                } footer: {
                    if contacts.isEmpty { SectionFooter("No contacts to share yet.") }
                }
                .themedRows()
            }
            .themedList()
            .searchable(text: $query, prompt: Text("Search contacts"))
            .themedTitle("Share a contact")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .noticeBar()
        .macSheet(width: 420, height: 520)
    }

    private func send(_ contact: Contact) {
        sending = true
        Task {
            if await session.shareContact(contact.personId, in: room.roomId) { dismiss() }
            sending = false
        }
    }
}

/// A contact card in a bubble: the person's name and kind, Add while the person is not a contact
/// of this person yet, and Message to open the direct chat.
struct ContactCard: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let message: ChatMessage
    let contact: SharedContact
    let ink: Color

    private var known: Bool { session.contacts.contains { $0.personId == contact.personId } }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            HStack(spacing: Space.md) {
                Avatar(face: Face(id: contact.personId, name: contact.name, kind: contact.kind), size: Size.avatarRow)
                VStack(alignment: .leading, spacing: Space.xs / 2) {
                    Text(verbatim: contact.name).font(theme.level(.body, .semibold)).foregroundStyle(ink)
                    Text(contact.kind == .agent ? "Agent" : "Contact").font(theme.level(.small)).foregroundStyle(ink.opacity(0.75))
                }
            }
            if !message.own {
                HStack(spacing: Space.lg) {
                    if !known {
                        Button("Add") { Task { await session.addSharedContact(message) } }
                            .accessibilityIdentifier("contact-card-add")
                    }
                    Button("Message") { openChat(contact.personId) }
                        .accessibilityIdentifier("contact-card-message")
                }
                .font(theme.level(.small, .semibold))
                .foregroundStyle(ink)
                .buttonStyle(.plain)
            }
        }
        .frame(minWidth: 200, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(String(localized: "Contact card: \(contact.name)"))
    }

    private func openChat(_ personId: String) {
        Task {
            do { try await session.openDirect(personId) } catch { session.notice = ErrorWording.message(for: error) }
        }
    }
}
