import SwiftUI

/// Which contacts a room can invite and how the pick reads back.
enum PeoplePicking {
    /// The contacts a room can invite: not blocked, and not in the room already.
    static func invitable(_ contacts: [Contact], room: RoomInfo) -> [Contact] {
        let inRoom = Set(room.members.compactMap(\.personId))
        return contacts.filter { !$0.blocked && !inRoom.contains($0.personId) }
    }

    /// The contacts whose name holds `query`, in any case; all of them for an empty query.
    static func matching(_ contacts: [Contact], _ query: String) -> [Contact] {
        let wanted = query.trimmingCharacters(in: .whitespaces)
        return wanted.isEmpty ? contacts : contacts.filter { $0.name.localizedCaseInsensitiveContains(wanted) }
    }

    /// What the notice says once the invitations left: `Invitation sent to Ivy. Ivy joins Crew after accepting.`
    static func sentNotice(_ names: [String], room: String) -> String {
        guard let last = names.last else { return "" }
        if names.count == 1 { return "Invitation sent to \(last). \(last) joins \(room) after accepting." }
        let listed = names.dropLast().joined(separator: ", ") + " and " + last
        return "Invitations sent to \(listed). Each joins \(room) after accepting."
    }
}

/// Add people: picks contacts, with a search over their names, and invites them into a group room.
/// Each invitation waits in the person's sealed mailbox, and this device lets them in once they accept.
struct AddPeopleView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    let room: RoomInfo
    let title: String
    @State private var query = ""
    @State private var picked: Set<String> = []
    @State private var busy = false
    @State private var error: String?

    private var candidates: [Contact] { PeoplePicking.invitable(session.contacts, room: room) }
    private var chosen: [Contact] { candidates.filter { picked.contains($0.personId) } }

    var body: some View {
        NavigationStack {
            GroupedList {
                if candidates.isEmpty {
                    Section { note(emptyNote) }.themedRows()
                } else {
                    picker
                }
                if let error { ErrorText(error).accessibilityIdentifier("add-people-error").themedRows() }
            }
            .themedList()
            .themedTitle("Add people")
            .toolbar { toolbar }
        }
        .interactiveDismissDisabled(busy)
        .macSheet(width: 440, height: 520)
    }

    @ViewBuilder
    private var picker: some View {
        Section {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(theme.palette.muted).accessibilityHidden(true)
                TextField("Search contacts", text: $query, prompt: Text("Search contacts"))
                    .labelsHidden()
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("people-search")
            }
        }
        .themedRows()
        Section {
            let shown = PeoplePicking.matching(candidates, query)
            if shown.isEmpty { note("No contact matches this search.") }
            ForEach(shown, id: \.personId) { contact in
                PickRow(contact: contact, picked: picked.contains(contact.personId)) { toggle(contact.personId) }
            }
        } header: {
            SectionTitle("Contacts")
        } footer: {
            SectionFooter("Each invitation waits in the person's mailbox. This device lets them into \(title) once they accept.")
        }
        .themedRows()
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("cancel-add-people") }
        ToolbarItem(placement: .confirmationAction) {
            if busy {
                ProgressView().controlSize(.small)
            } else {
                Button(chosen.count > 1 ? "Invite \(chosen.count)" : "Invite", action: invite)
                    .disabled(chosen.isEmpty)
                    .accessibilityIdentifier("invite-picked")
            }
        }
    }

    private var emptyNote: String {
        session.contacts.isEmpty ? "No contacts yet. Add a friend from Contacts first." : "Every contact is in this room."
    }

    private func note(_ text: String) -> some View {
        Text(text).font(theme.font(.body)).foregroundStyle(theme.palette.muted)
    }

    private func toggle(_ personId: String) {
        if picked.contains(personId) { picked.remove(personId) } else { picked.insert(personId) }
    }

    private func invite() {
        let people = chosen
        busy = true
        Task {
            do {
                try await session.inviteContacts(people.map(\.personId), to: room.roomId)
                session.notice = PeoplePicking.sentNotice(people.map(\.name), room: title)
                dismiss()
            } catch {
                self.error = ErrorWording.message(for: error)
                busy = false
            }
        }
    }
}

/// A contact to pick: the whole row toggles, and a check shows the state. Terminal writes it `[x]`.
private struct PickRow: View {
    @Environment(\.theme) private var theme
    let contact: Contact
    let picked: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 12) {
                Avatar(face: Face(contact), size: 40)
                Text(contact.name).font(theme.font(.body, .semibold)).foregroundStyle(theme.palette.ink).lineLimit(1)
                if contact.kind == .agent { AiLabel() }
                Spacer(minLength: 8)
                check
            }
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(picked ? .isSelected : [])
        .accessibilityIdentifier("pick-contact")
    }

    @ViewBuilder
    private var check: some View {
        if theme.terminal {
            Text(picked ? "[x]" : "[ ]")
                .font(theme.font(.body, .bold))
                .foregroundStyle(picked ? theme.palette.action : theme.palette.outline)
        } else {
            Image(systemName: picked ? "checkmark.circle.fill" : "circle")
                .font(theme.font(.title3))
                .foregroundStyle(picked ? theme.palette.tint : theme.palette.outline)
        }
    }
}
