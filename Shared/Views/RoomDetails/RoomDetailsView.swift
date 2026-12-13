import SwiftUI

/// A room's details: its photo, title and description, the people waiting to join, the members
/// with what each is doing, what the room shared, its starred messages, how it notifies, the
/// admins' settings, and Leave. Ordinary members see no admin control.
struct RoomDetailsView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    let room: RoomInfo
    @State private var error: String?
    @State private var blocking: BlockTarget?
    @State private var reporting: ReportTarget?
    @State private var opened: MemberInfo?
    @State private var leaving = false

    /// The room as the session holds it now, so a change shows at once.
    private var live: RoomInfo {
        session.rooms.first { $0.roomId == room.roomId } ?? room
    }

    var body: some View {
        NavigationStack {
            GroupedList {
                RoomHeaderSection(room: live)
                waiting
                members
                RoomContentSection(room: live) { dismiss() }
                if !live.devices { RoomNotificationsSection(roomId: live.roomId) }
                if live.admin && live.peer == nil {
                    RoomSettingsSection(room: live)
                    InviteLinksSection(room: live)
                }
                leave
            }
            .themedList()
            .themedTitle(live.peer == nil ? "Room details" : "Room details")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .blockConfirmation($blocking, block: block)
            .sheet(item: $reporting) { ReportSheet(target: $0).themed() }
            .sheet(item: $opened) { MemberSheet(room: live, deviceId: $0.deviceId).themed() }
            .confirmationDialog("Leave this room?", isPresented: $leaving, titleVisibility: .visible) {
                Button("Leave", role: .destructive, action: leaveRoom).accessibilityIdentifier("confirm-leave")
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("You stop receiving its messages and can no longer write in it. This device deletes the room's keys, and the room leaves your list. Others keep what was said.")
            }
        }
        .noticeBar()
        .macSheet(width: 480, height: 640)
    }

    @ViewBuilder
    private var waiting: some View {
        let pending = session.pending.filter { $0.roomId == room.roomId }
        if !pending.isEmpty {
            Section {
                ForEach(pending, id: \.requestId) { JoinRequestRow(request: $0) }
            } header: {
                SectionTitle("Waiting to join")
            }
            .themedRows()
        }
    }

    private var members: some View {
        Section {
            ForEach(live.members, id: \.deviceId) { member in
                MemberRow(
                    member: member, roomId: room.roomId, status: MemberStatus.line(member, session.activity[room.roomId]), working: working(member),
                    failed: { error = $0 }, block: { blocking = $0 },
                    report: { reporting = Reporting.target(member, in: live) }, open: { opened = member }
                )
            }
            if let error { ErrorText(error) }
        } header: {
            SectionTitle("\(live.members.count) members")
        } footer: {
            SectionFooter("Messages and names are end to end encrypted with MLS. The relay keeps sealed messages for 30 days and holds no member list.")
        }
        .themedRows()
    }

    private var leave: some View {
        Section {
            Button(live.peer == nil ? "Leave room" : "Leave room", role: .destructive) { leaving = true }
                .rowButton()
                .accessibilityIdentifier("leave-room")
        }
        .themedRows()
    }

    private func working(_ member: MemberInfo) -> Bool {
        session.activity[room.roomId]?.first { $0.deviceId == member.deviceId }?.presence == .working
    }

    private func block(_ person: BlockTarget) {
        Task {
            do {
                try await session.block(person.personId, name: person.name)
                error = nil
            } catch {
                self.error = ErrorWording.message(for: error)
            }
        }
    }

    private func leaveRoom() {
        Task {
            do {
                try await session.leaveRoom(room.roomId)
                dismiss()
            } catch {
                self.error = ErrorWording.message(for: error)
            }
        }
    }
}

extension MemberInfo: Identifiable {
    public var id: String { deviceId }
}

/// The line under a member's name: what its device is doing, with the step an agent at work names.
enum MemberStatus {
    static func line(_ member: MemberInfo, _ activity: [Activity]?) -> String? {
        let current = activity?.first { $0.deviceId == member.deviceId }
        return switch current?.presence {
        case .working: current?.step ?? String(localized: "Working on it")
        case .online: String(localized: "Online")
        case .away: String(localized: "Away")
        case .offline, nil: nil
        }
    }
}
