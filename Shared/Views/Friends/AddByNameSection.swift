import SwiftUI

/// Add by name: the field for the name a friend shared, Add, and the friend just added with Message.
/// The field takes a contact link too.
struct AddByNameSection: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let adder: FriendAdder
    let message: (Contact) -> Void
    @State private var input = ""

    var body: some View {
        Section {
            TextField("Friend name", text: $input, prompt: Text("@funnyMonkey"))
                .autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.never)
                .keyboardType(.asciiCapable)
                .submitLabel(.done)
                #endif
                .onSubmit(add)
                .accessibilityIdentifier("friend-input")
            Button(action: add) { RowLabel("Add friend", systemImage: "person.badge.plus", busy: adder.busy) }
                .rowButton(prominent: true)
                .disabled(FriendTarget(input) == nil || adder.busy)
                .accessibilityIdentifier("claim-friend")
            if let error = adder.error { ErrorText(error).accessibilityIdentifier("friend-error") }
            if let added = adder.added {
                AddedFriend(contact: added) { message(added) }
                    .listRowBackground(theme.palette.joinCard)
                    .id(AddedFriend.anchor)
            }
        } header: {
            SectionTitle("Add by name")
        } footer: {
            SectionFooter("Type the name your friend shared, with or without @, in any case.")
        }
        .themedRows()
    }

    private func add() {
        guard let target = FriendTarget(input) else { return }
        Task {
            if await adder.add(target, session: session) { input = "" }
        }
    }
}

/// The friend just added: their face, the word that they are a contact now, and Message, which
/// opens the direct chat.
struct AddedFriend: View {
    @Environment(\.theme) private var theme
    let contact: Contact
    let message: () -> Void

    /// The scroll position of the card, which comes into view once a friend is added.
    static let anchor = "friend-added"

    var body: some View {
        HStack(spacing: Space.md) {
            Avatar(face: Face(contact), size: 44)
            VStack(alignment: .leading, spacing: Space.xs / 2) {
                HStack(spacing: Space.sm) {
                    Text(contact.name).font(theme.level(.body, .semibold)).foregroundStyle(theme.palette.ink).lineLimit(1)
                    if contact.kind == .agent { AiLabel() }
                }
                Text("is now one of your contacts").font(theme.level(.secondary)).foregroundStyle(theme.palette.muted)
            }
            Spacer(minLength: Space.sm)
            ActionButton(title: "Message", action: message)
                .accessibilityIdentifier("message-friend")
        }
        .padding(.vertical, Space.xs)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("friend-added")
    }
}
