import SwiftUI

/// What the person does with a member outside this room: a private chat, and the member as a
/// contact, added or removed here.
struct PersonActionsSection: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    let member: MemberInfo
    let personId: String
    let failed: (String?) -> Void
    @State private var removing = false

    var body: some View {
        Section {
            Button { run { try await session.openDirect(personId); dismiss() } } label: {
                RowLabel("Message", systemImage: "bubble.left")
            }
            .rowButton()
            .accessibilityIdentifier("member-sheet-message")
            if session.contact(for: member) != nil {
                HStack {
                    RowLabel("In your contacts", systemImage: "person.crop.circle.badge.checkmark")
                    Spacer()
                    Button("Remove", role: .destructive) { removing = true }
                        .buttonStyle(.borderless)
                        .accessibilityIdentifier("member-sheet-remove-contact")
                }
                .accessibilityIdentifier("member-sheet-contact")
            } else {
                Button { run { try await session.addContact(personId: personId) } } label: {
                    RowLabel("Add contact", systemImage: "person.badge.plus")
                }
                .rowButton()
                .accessibilityIdentifier("member-sheet-add-contact")
            }
        }
        .themedRows()
        .confirmationDialog(String(localized: "Remove \(member.name) from your contacts?"), isPresented: $removing, titleVisibility: .visible) {
            Button("Remove contact", role: .destructive) { run { try await session.removeContact(personId) } }
                .accessibilityIdentifier("confirm-remove-contact")
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The rooms you share stay as they are.")
        }
    }

    private func run(_ action: @escaping () async throws -> Void) {
        Task {
            do { try await action(); failed(nil) } catch { failed(ErrorWording.message(for: error)) }
        }
    }
}

/// The other rooms the person shares with a member; a tap opens one.
struct CommonRoomsSection: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let personId: String
    let besides: String
    let open: (String) -> Void

    var body: some View {
        let rooms = CommonRooms.of(personId, in: session.rooms, besides: besides)
        if !rooms.isEmpty {
            Section {
                ForEach(rooms, id: \.roomId) { room in
                    let name = session.displayName(room) ?? String(localized: "Untitled room")
                    Button { open(room.roomId) } label: {
                        HStack(spacing: Space.md) {
                            Avatar(face: Face(id: room.roomId, name: name, kind: .human), size: 32)
                            Text(verbatim: name)
                                .font(theme.level(.body))
                                .foregroundStyle(theme.palette.ink)
                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("common-room")
                }
            } header: {
                SectionTitle(rooms.count == 1 ? "1 room in common" : "\(rooms.count) rooms in common")
            }
            .themedRows()
        }
    }
}

/// The rooms, not direct chats, where a person is a member besides the one on screen.
enum CommonRooms {
    static func of(_ personId: String, in rooms: [RoomInfo], besides roomId: String) -> [RoomInfo] {
        rooms.filter { room in
            room.roomId != roomId && room.peer == nil && !room.devices && room.members.contains { $0.personId == personId }
        }
    }
}
