import SwiftUI

/// Before the last admin leaves a room others remain in, they name a new admin; the room then
/// lets them go. The core refuses the leave until then (code last_admin).
struct ChooseAdminSheet: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    let room: RoomInfo
    /// Runs once the person left.
    let left: () -> Void
    @State private var busy: String?
    @State private var error: String?

    private var candidates: [MemberInfo] {
        let live = session.rooms.first { $0.roomId == room.roomId } ?? room
        return live.members.filter { !session.isOwnDevice($0) }
    }

    var body: some View {
        NavigationStack {
            GroupedList {
                Section {
                    ForEach(candidates, id: \.deviceId) { member in
                        Button { hand(to: member) } label: {
                            HStack(spacing: Space.md) {
                                Avatar(face: Face(member), size: 36)
                                Text(verbatim: member.name).font(theme.level(.body)).foregroundStyle(theme.palette.ink)
                                Spacer()
                                if busy == member.deviceId { ProgressView().controlSize(.small) }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(busy != nil)
                        .accessibilityIdentifier("new-admin")
                    }
                    if let error { ErrorText(error) }
                } footer: {
                    SectionFooter("You're this room's only admin. Choose who takes over, then you leave.")
                }
                .themedRows()
            }
            .themedList()
            .themedTitle("Choose a new admin")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .macSheet(width: 420, height: 480)
    }

    private func hand(to member: MemberInfo) {
        busy = member.deviceId
        Task {
            do {
                try await session.setAdmin(member, in: room.roomId, true)
                try await session.leaveRoom(room.roomId)
                dismiss()
                left()
            } catch {
                self.error = ErrorWording.message(for: error)
            }
            busy = nil
        }
    }
}
