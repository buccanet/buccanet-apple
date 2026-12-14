import SwiftUI

/// A direct chat's details, the other person's contact info: their photo and name, the safety
/// number to compare, what the chat shared and starred, how it notifies, its lock and how long its
/// messages last, then Report and Block. Two people share it, so there is no members list.
struct ContactInfoSections: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    @Environment(RoomLocks.self) private var locks
    let room: RoomInfo
    /// Closes the details, so a message opened from here shows in the chat.
    let close: () -> Void
    let report: (MemberInfo) -> Void
    let block: (BlockTarget) -> Void
    @State private var number: String?
    @State private var error: String?

    /// The other person's device in the chat.
    private var peer: MemberInfo? {
        room.members.first { $0.personId == room.peer && !session.isOwnDevice($0) }
    }

    var body: some View {
        if let peer {
            Section { header(peer).frame(maxWidth: .infinity).listRowBackground(Color.clear) }
            SafetyNumberSection(member: peer, number: number) { verified in verify(peer, verified) }
                .task(id: peer.deviceId) { number = await session.safetyNumber(of: peer.deviceId) }
        }
        RoomContentSection(room: room, close: close)
        RoomNotificationsSection(roomId: room.roomId)
        lock
        if room.admin { RoomSettingsSection(room: room) }
        if let peer { PersonSafetySection(member: peer, report: { report(peer) }, block: block) }
    }

    private func header(_ peer: MemberInfo) -> some View {
        VStack(spacing: Space.sm) {
            Avatar(face: Face(peer), size: 112)
            HStack(spacing: Space.xs) {
                Text(verbatim: peer.name).font(theme.level(.title, .bold)).foregroundStyle(theme.palette.ink)
                if peer.verified { VerifiedMark() }
            }
            .accessibilityAddTraits(.isHeader)
            if let status = MemberStatus.line(peer, session.activity[room.roomId]) {
                Text(status).font(theme.level(.secondary)).foregroundStyle(theme.palette.muted)
            }
            if let error { ErrorText(error) }
        }
        .padding(.vertical, Space.sm)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("contact-info-header")
    }

    private var lock: some View {
        Section {
            Toggle(ChatWording.lock(room), isOn: Binding(
                get: { room.locked },
                set: { _ in Task { await locks.toggle(room, in: session) } }
            ))
            .accessibilityIdentifier("chat-lock")
        } footer: {
            SectionFooter("Opening a locked chat asks for Face ID, Touch ID or the passcode, and the list shows nothing of it.")
        }
        .themedRows()
    }

    private func verify(_ peer: MemberInfo, _ verified: Bool) {
        Task {
            do {
                try await session.setVerified(peer.deviceId, verified)
                number = await session.safetyNumber(of: peer.deviceId)
                error = nil
            } catch {
                self.error = ErrorWording.message(for: error)
            }
        }
    }
}
