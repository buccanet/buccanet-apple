import SwiftUI

/// One member of a room, from a mention or the members list: who they are, a private chat or a
/// contact, the safety number to compare with theirs (and its code to scan on the iPhone) and Mark
/// as verified, the admin's actions on them, and Report and Block, each asking first and saying
/// what it does.
struct MemberSheet: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    let room: RoomInfo
    let deviceId: String
    @State private var number: String?
    @State private var error: String?
    @State private var blocking: BlockTarget?
    @State private var reporting: ReportTarget?
    @State private var removing = false

    private var live: RoomInfo { session.rooms.first { $0.roomId == room.roomId } ?? room }
    private var member: MemberInfo? { live.members.first { $0.deviceId == deviceId } }

    var body: some View {
        NavigationStack {
            GroupedList {
                if let member {
                    Section { header(member).frame(maxWidth: .infinity).listRowBackground(Color.clear) }
                    if !session.isOwnDevice(member) {
                        SafetyNumberSection(member: member, number: number) { verify(member, $0) }
                        // A direct chat holds the two people only: no role to give and no one to remove.
                        if live.admin && live.peer == nil { adminSection(member) }
                        PersonSafetySection(member: member, report: { reporting = Reporting.target(member, in: live) }, block: { blocking = $0 })
                    }
                }
                if let error { ErrorText(error).themedRows() }
            }
            .themedList()
            .themedTitle("Member")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .blockConfirmation($blocking) { target in run { try await session.block(target.personId, name: target.name) } }
            .sheet(item: $reporting) { ReportSheet(target: $0).themed() }
            .confirmationDialog(removeTitle, isPresented: $removing, titleVisibility: .visible) {
                Button("Remove", role: .destructive) { if let member { run { try await session.removeMember(member, from: room.roomId); dismiss() } } }
                Button("Cancel", role: .cancel) {}
            }
        }
        .task { number = await session.safetyNumber(of: deviceId) }
        .noticeBar()
        .macSheet(width: 440, height: 620)
    }

    private var removeTitle: String {
        String(localized: "Remove \(member?.name ?? "") from the room?")
    }

    private func header(_ member: MemberInfo) -> some View {
        VStack(spacing: Space.sm) {
            Avatar(face: Face(member), size: 88)
            HStack(spacing: Space.xs) {
                Text(verbatim: member.name).font(theme.level(.title)).foregroundStyle(theme.palette.ink)
                if member.verified { VerifiedMark() }
            }
            HStack(spacing: Space.xs) {
                if member.kind == .agent { AiLabel() }
                if member.admin { AdminBadge() }
            }
            if let personId = member.personId, !session.isOwnDevice(member) { chat(personId, member) }
        }
        .padding(.vertical, Space.sm)
    }

    /// Message in a private chat for a contact, Add contact for anyone else; both act outside this room.
    @ViewBuilder
    private func chat(_ personId: String, _ member: MemberInfo) -> some View {
        if session.contact(for: member) != nil {
            Button("Message privately") { run { try await session.openDirect(personId); dismiss() } }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("member-sheet-message")
        } else {
            Button("Add contact") { run { try await session.addContact(personId: personId) } }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("member-sheet-add-contact")
        }
    }

    private func adminSection(_ member: MemberInfo) -> some View {
        Section {
            Button(member.admin ? "Take back admin role" : "Make admin") {
                run { try await session.setAdmin(member, in: room.roomId, !member.admin) }
            }
            .rowButton()
            .accessibilityIdentifier("member-admin")
            Button("Remove from the room", role: .destructive) { removing = true }
                .rowButton()
                .accessibilityIdentifier("member-remove")
        } header: {
            SectionTitle("In this room")
        }
        .themedRows()
    }

    private func verify(_ member: MemberInfo, _ verified: Bool) {
        run { try await session.setVerified(member.deviceId, verified) }
    }

    private func run(_ action: @escaping () async throws -> Void) {
        Task {
            do { try await action(); error = nil } catch { self.error = ErrorWording.message(for: error) }
        }
    }
}

/// Report and Block for one person, each asking first; Block only while the person is not blocked.
struct PersonSafetySection: View {
    @Environment(Session.self) private var session
    let member: MemberInfo
    let report: () -> Void
    let block: (BlockTarget) -> Void

    var body: some View {
        Section {
            Button("Report…", role: .destructive, action: report)
                .rowButton()
                .accessibilityIdentifier("member-sheet-report")
            if let personId = member.personId, session.blockedPerson(of: member) == nil {
                Button("Block…", role: .destructive) { block(BlockTarget(personId: personId, name: member.name)) }
                    .rowButton()
                    .accessibilityIdentifier("member-sheet-block")
            }
        } footer: {
            SectionFooter("Report sends what you choose to the relay's operator and blocks nobody. Block keeps this person's invitations away and leaves your shared rooms as they are.")
        }
        .themedRows()
    }
}

/// The badge of a room admin.
struct AdminBadge: View {
    @Environment(\.theme) private var theme

    var body: some View {
        Text("Admin")
            .font(theme.level(.small, .semibold))
            .foregroundStyle(theme.palette.tint)
            .padding(.horizontal, Space.sm)
            .padding(.vertical, 2)
            .overlay { Capsule().strokeBorder(theme.palette.tint, lineWidth: 1) }
            .accessibilityIdentifier("admin-badge")
    }
}

/// The mark of a member checked by safety number.
struct VerifiedMark: View {
    @Environment(\.theme) private var theme

    var body: some View {
        Image(systemName: "checkmark.seal.fill")
            .foregroundStyle(theme.palette.tint)
            .accessibilityLabel("Verified")
            .accessibilityIdentifier("verified-mark")
    }
}
