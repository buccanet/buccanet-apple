import SwiftUI

/// What an admin decides for everyone in the room: who can write, how long new messages last,
/// whether new members receive earlier messages, and whether joining waits for an admin. A member
/// who is no admin reads them without changing them. A direct chat, where both people decide,
/// offers how long new messages last only. Each change shows in the conversation.
struct RoomSettingsSection: View {
    @Environment(Session.self) private var session
    let room: RoomInfo
    @State private var error: String?

    /// The room as the session holds it now, so a change shows at once.
    private var live: RoomInfo {
        session.rooms.first { $0.roomId == room.roomId } ?? room
    }

    var body: some View {
        messages
        if room.peer == nil { approval }
    }

    private var messages: some View {
        Section {
            if room.peer == nil {
                Picker("Who can send messages", selection: binding(\.adminsOnly) { .changing(adminsOnly: $0) }) {
                    Text("Everyone").tag(false)
                    Text("Only admins").tag(true)
                }
                .accessibilityIdentifier("setting-admins-only")
            }
            Picker("Disappearing messages", selection: binding(\.disappearingSecs) { .changing(disappearingSecs: $0) }) {
                ForEach(DisappearingTime.choices, id: \.self) { Text(DisappearingTime.label($0)).tag($0) }
            }
            .accessibilityIdentifier("setting-disappearing")
            if room.peer == nil {
                Toggle("New members receive earlier messages", isOn: binding(\.shareHistory) { .changing(shareHistory: $0) })
                    .accessibilityIdentifier("setting-share-history")
            }
            if let error { ErrorText(error) }
        } header: {
            SectionTitle(room.peer == nil ? "Admin settings" : "Messages")
        } footer: {
            if room.admin || room.peer != nil {
                SectionFooter("Disappearing messages apply to new messages and leave every device once their time is up.")
            } else {
                SectionFooter("Only admins can change this.")
            }
        }
        .disabled(!room.admin && room.peer == nil)
        .themedRows()
    }

    /// Whether someone who opens an invite link waits for an admin. Turning it off lets in
    /// everyone who is waiting.
    private var approval: some View {
        Section {
            Toggle("Approve new members", isOn: binding(\.policy.approval) { .changing(approval: $0) })
                .accessibilityIdentifier("setting-approval")
        } footer: {
            SectionFooter(live.policy.approval
                ? "An admin lets in each person or agent who opens an invite link."
                : "Anyone with an invite link joins at once. Turning approval off lets in everyone who is waiting.")
        }
        .disabled(!room.admin)
        .themedRows()
    }

    /// A setting read from the room as the session holds it, written through one edit.
    private func binding<Value>(_ path: KeyPath<RoomInfo, Value>, edit: @escaping (Value) -> SettingsEdit) -> Binding<Value> {
        Binding {
            live[keyPath: path]
        } set: { value in
            Task {
                do {
                    try await session.setRoomSettings(room.roomId, edit(value))
                    error = nil
                } catch {
                    self.error = ErrorWording.message(for: error)
                }
            }
        }
    }
}
