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
        if names.count == 1 { return String(localized: "Invitation sent to \(last). \(last) joins \(room) after accepting.") }
        let listed = names.formatted(.list(type: .and))
        return String(localized: "Invitations sent to \(listed). Each joins \(room) after accepting.")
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
            HStack(spacing: Space.sm) {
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
            if shown.isEmpty { note(String(localized: "No contact matches this search.")) }
            ForEach(shown, id: \.personId) { contact in
                PickRow(contact: contact, picked: picked.contains(contact.personId)) { toggle(contact.personId) }
                    .disabled(!contact.invitable)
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
                Button(chosen.count > 1 ? String(localized: "Invite \(chosen.count)") : String(localized: "Invite"), action: invite)
                    .disabled(chosen.isEmpty)
                    .accessibilityIdentifier("invite-picked")
            }
        }
    }

    private var emptyNote: String {
        session.contacts.isEmpty
            ? String(localized: "No contacts yet. Add a friend from Contacts first.")
            : String(localized: "Every contact is in this room.")
    }

    private func note(_ text: String) -> some View {
        Text(verbatim: text).font(theme.level(.body)).foregroundStyle(theme.palette.muted)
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
/// A person whose mailbox this device does not know yet is greyed out as not reachable yet.
struct PickRow: View {
    @Environment(\.theme) private var theme
    let contact: Contact
    let picked: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: Space.md) {
                Avatar(face: Face(contact), size: 40)
                VStack(alignment: .leading, spacing: Space.xs / 2) {
                    Text(contact.name).font(theme.level(.body, .semibold)).foregroundStyle(theme.palette.ink).lineLimit(1)
                    if !contact.invitable {
                        Text("Not reachable yet").font(theme.level(.meta)).foregroundStyle(theme.palette.muted)
                    }
                }
                if contact.kind == .agent { AiLabel() }
                Spacer(minLength: Space.sm)
                SelectionMark(picked: picked)
            }
            .padding(.vertical, Space.xs / 2)
            .opacity(contact.invitable ? 1 : 0.5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(picked ? .isSelected : [])
        .accessibilityIdentifier("pick-contact")
    }
}
