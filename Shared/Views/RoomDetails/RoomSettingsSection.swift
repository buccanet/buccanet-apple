import SwiftUI

/// What an admin decides for everyone in the room: who can write, how long new messages last,
/// and whether new members receive earlier messages. A member who is no admin reads them without
/// changing them. A direct chat, where both people decide, offers how long new messages last only.
/// Each change shows in the conversation.
struct RoomSettingsSection: View {
    @Environment(Session.self) private var session
    let room: RoomInfo
    @State private var error: String?

    var body: some View {
        Section {
            if room.peer == nil {
                Picker("Who can send messages", selection: binding(\.adminsOnly) { SettingsEdit(adminsOnly: $0, disappearingSecs: nil, shareHistory: nil) }) {
                    Text("Everyone").tag(false)
                    Text("Only admins").tag(true)
                }
                .accessibilityIdentifier("setting-admins-only")
            }
            Picker("Disappearing messages", selection: binding(\.disappearingSecs) { SettingsEdit(adminsOnly: nil, disappearingSecs: $0, shareHistory: nil) }) {
                ForEach(DisappearingTime.choices, id: \.self) { Text(DisappearingTime.label($0)).tag($0) }
            }
            .accessibilityIdentifier("setting-disappearing")
            if room.peer == nil {
                Toggle("New members receive earlier messages", isOn: binding(\.shareHistory) { SettingsEdit(adminsOnly: nil, disappearingSecs: nil, shareHistory: $0) })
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

    /// A setting read from the room as the session holds it, written through one edit.
    private func binding<Value>(_ path: KeyPath<RoomInfo, Value>, edit: @escaping (Value) -> SettingsEdit) -> Binding<Value> {
        Binding {
            (session.rooms.first { $0.roomId == room.roomId } ?? room)[keyPath: path]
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
