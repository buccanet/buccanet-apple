import SwiftUI

/// The first step of a new group: the people chosen sit as removable chips above a search, and
/// the search's results stay apart from the choice, so clearing it keeps everyone picked.
struct GroupPeopleStep: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    @Bindable var form: GroupForm
    let next: () -> Void
    @State private var query = ""

    private var contacts: [Contact] { session.contacts.filter { !$0.blocked } }

    var body: some View {
        GroupedList {
            if !form.picked.isEmpty { chips }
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
                let shown = PeoplePicking.matching(contacts, query)
                if shown.isEmpty {
                    Text(contacts.isEmpty ? "No contacts yet. You can add people once the group exists." : "No contact matches this search.")
                        .font(theme.level(.body))
                        .foregroundStyle(theme.palette.muted)
                }
                ForEach(shown, id: \.personId) { contact in
                    PickRow(contact: contact, picked: form.picked.contains(contact.personId)) { form.toggle(contact.personId) }
                        .disabled(!contact.invitable)
                }
            } header: {
                SectionTitle("Contacts")
            } footer: {
                SectionFooter("Each person gets an invitation in their mailbox and joins once they accept.")
            }
            .themedRows()
        }
        .themedList()
        .themedTitle("New group")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Next", action: next).accessibilityIdentifier("group-next")
            }
        }
    }

    /// The people chosen, each removed by a tap on its cross.
    private var chips: some View {
        Section {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Space.sm) {
                    ForEach(form.picked, id: \.self) { personId in
                        if let contact = session.contacts.first(where: { $0.personId == personId }) { chip(contact) }
                    }
                }
                .padding(.vertical, Space.xs)
            }
        } header: {
            SectionTitle("\(form.picked.count) chosen")
        }
        .themedRows()
    }

    private func chip(_ contact: Contact) -> some View {
        Button { form.toggle(contact.personId) } label: {
            HStack(spacing: Space.xs) {
                Avatar(face: Face(contact), size: Size.avatarBar)
                Text(verbatim: contact.name).font(theme.level(.secondary, .semibold)).foregroundStyle(theme.palette.ink).lineLimit(1)
                Image(systemName: "xmark.circle.fill").foregroundStyle(theme.palette.muted)
            }
            .padding(.leading, Space.xs)
            .padding(.trailing, Space.sm)
            .padding(.vertical, Space.xs)
            .background(theme.palette.quietFill, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(String(localized: "Remove \(contact.name)"))
        .accessibilityIdentifier("group-chip")
    }
}
