import SwiftUI

/// The room's members with what each is doing, the people waiting to join, and a word on privacy.
struct MembersView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    let room: RoomInfo
    @State private var error: String?
    @State private var blocking: BlockTarget?
    @State private var reporting: ReportTarget?

    var body: some View {
        NavigationStack {
            GroupedList {
                let pending = session.pending.filter { $0.roomId == room.roomId }
                if !pending.isEmpty {
                    Section {
                        ForEach(pending, id: \.requestId) { JoinRequestRow(request: $0) }
                    } header: {
                        SectionTitle("Waiting to join")
                    }
                    .themedRows()
                }
                Section {
                    ForEach(live.members, id: \.deviceId) { member in
                        MemberRow(
                            member: member, roomId: room.roomId, status: status(of: member), working: working(member),
                            failed: { error = $0 }, block: { blocking = $0 },
                            report: { reporting = Reporting.target(member, in: room) }
                        )
                    }
                    if let error { ErrorText(error) }
                } header: {
                    SectionTitle("\(live.members.count) members")
                } footer: {
                    SectionFooter("Messages and names are end to end encrypted with MLS. The relay keeps sealed messages for 30 days and holds no member list.")
                }
                .themedRows()
                if !room.devices { RoomNotificationsSection(roomId: room.roomId) }
            }
            .themedList()
            .themedTitle("People")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .blockConfirmation($blocking, block: block)
            .sheet(item: $reporting) { ReportSheet(target: $0).themed() }
        }
        .noticeBar()
        .macSheet(width: 480, height: 560)
    }

    /// The room as the session holds it now, so a member silenced or let in shows at once.
    private var live: RoomInfo {
        session.rooms.first { $0.roomId == room.roomId } ?? room
    }

    private func activity(of member: MemberInfo) -> Activity? {
        session.activity[room.roomId]?.first { $0.deviceId == member.deviceId }
    }

    private func working(_ member: MemberInfo) -> Bool {
        activity(of: member)?.presence == .working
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

    /// The line under a member's name: admin, and what its device is doing, with the step an agent at work names.
    private func status(of member: MemberInfo) -> String? {
        let doing: String? = switch activity(of: member)?.presence {
        case .working: activity(of: member)?.step ?? String(localized: "Working on it")
        case .online: String(localized: "Online")
        case .away: String(localized: "Away")
        case .offline, nil: nil
        }
        let parts = [member.admin ? String(localized: "Admin") : nil, doing].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

private struct MemberRow: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    let member: MemberInfo
    let roomId: String
    let status: String?
    let working: Bool
    let failed: (String?) -> Void
    let block: (BlockTarget) -> Void
    let report: () -> Void
    @State private var busy = false

    var body: some View {
        HStack(spacing: Space.md) {
            Avatar(face: Face(member), size: 40)
            VStack(alignment: .leading, spacing: Space.xs / 2) {
                HStack(spacing: Space.sm) {
                    Text(verbatim: member.deviceId == session.me?.deviceId ? String(localized: "\(member.name) (you)") : member.name)
                        .font(theme.level(.body, .semibold))
                        .foregroundStyle(theme.palette.ink)
                        .lineLimit(1)
                    if member.kind == .agent { AiLabel() }
                }
                if let status {
                    Text(status)
                        .font(theme.level(.secondary))
                        .foregroundStyle(working ? theme.palette.agentInk : theme.palette.muted)
                }
            }
            Spacer(minLength: Space.sm)
            action
        }
        .padding(.vertical, Space.xs / 2)
    }

    /// Message for a contact, Add contact for anyone else whose person is known, and Report,
    /// Silence notifications and Block behind the more button; Blocked for a person blocked. Nothing
    /// for this person's own devices. A member whose person this device never learned can be
    /// reported and silenced, not blocked.
    @ViewBuilder
    private var action: some View {
        if busy {
            ProgressView().controlSize(.small)
        } else if session.isOwnDevice(member) {
            EmptyView()
        } else if session.blockedPerson(of: member) != nil {
            Text("Blocked").font(theme.level(.secondary, .semibold)).foregroundStyle(theme.palette.error)
                .accessibilityIdentifier("member-blocked")
        } else {
            if let personId = member.personId { answer(personId) }
            PersonMenu(identifier: "member-actions") {
                Button("Report…", systemImage: "exclamationmark.bubble", action: report)
                    .accessibilityIdentifier("member-report")
                silence
                if let personId = member.personId {
                    Button("Block…", systemImage: "hand.raised", role: .destructive) {
                        block(BlockTarget(personId: personId, name: member.name))
                    }
                    .accessibilityIdentifier("member-block")
                }
            }
        }
    }

    /// Silence notifications, or Hear notifications for a member already silenced.
    private var silence: some View {
        let silenced = member.silenced
        return Button(silenced ? String(localized: "Hear notifications") : String(localized: "Silence notifications"), systemImage: silenced ? "bell" : "bell.slash") {
            run { try await session.setMemberSilenced(member, in: roomId, !silenced) }
        }
        .accessibilityIdentifier(silenced ? "member-unsilence" : "member-silence")
    }

    @ViewBuilder
    private func answer(_ personId: String) -> some View {
        if session.contact(for: member) != nil {
            Button("Message") { run { try await session.openDirect(personId); dismiss() } }
                .buttonStyle(.borderless)
                .font(theme.level(.body, .semibold))
                .accessibilityIdentifier("member-message")
        } else {
            Button("Add contact") { run { try await session.addContact(personId: personId) } }
                .buttonStyle(.borderless)
                .font(theme.level(.body, .semibold))
                .accessibilityIdentifier("member-add-contact")
        }
    }

    private func run(_ action: @escaping () async throws -> Void) {
        busy = true
        Task {
            do { try await action(); failed(nil) } catch { failed(ErrorWording.message(for: error)) }
            busy = false
        }
    }
}
