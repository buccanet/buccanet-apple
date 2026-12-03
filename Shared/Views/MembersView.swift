import SwiftUI

/// The room's members with what each is doing, the people waiting to join, and a word on privacy.
struct MembersView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    let room: RoomInfo
    @State private var error: String?

    var body: some View {
        NavigationStack {
            List {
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
                    ForEach(room.members, id: \.deviceId) { member in
                        MemberRow(member: member, status: status(of: member), working: working(member)) { message in
                            error = message
                        }
                    }
                    if let error { ErrorText(error) }
                } header: {
                    SectionTitle(room.members.count == 1 ? "1 member" : "\(room.members.count) members")
                } footer: {
                    Text("Messages and names are end to end encrypted with MLS. The relay keeps sealed messages for 30 days and holds no member list.")
                        .font(theme.font(.footnote))
                        .foregroundStyle(theme.palette.muted)
                }
                .themedRows()
            }
            .themedList()
            .themedTitle("People")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .macSheet(width: 480, height: 560)
    }

    private func activity(of member: MemberInfo) -> Activity? {
        session.activity[room.roomId]?.first { $0.deviceId == member.deviceId }
    }

    private func working(_ member: MemberInfo) -> Bool {
        activity(of: member)?.presence == .working
    }

    /// The line under a member's name: admin, and what its device is doing.
    private func status(of member: MemberInfo) -> String? {
        let doing: String? = switch activity(of: member)?.presence {
        case .working: "Working on it"
        case .online: "Online"
        case .away: "Away"
        case .offline, nil: nil
        }
        let parts = [member.admin ? "Admin" : nil, doing].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

private struct MemberRow: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    let member: MemberInfo
    let status: String?
    let working: Bool
    let failed: (String?) -> Void
    @State private var busy = false

    var body: some View {
        HStack(spacing: 12) {
            Avatar(face: Face(member), size: 40)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(member.name + (member.deviceId == session.me?.deviceId ? " (you)" : ""))
                        .font(theme.font(.body, .semibold))
                        .foregroundStyle(theme.palette.ink)
                        .lineLimit(1)
                    if member.kind == .agent { AiLabel() }
                }
                if let status {
                    Text(status)
                        .font(theme.font(.subheadline))
                        .foregroundStyle(working ? theme.palette.agentInk : theme.palette.muted)
                }
            }
            Spacer(minLength: 8)
            action
        }
        .padding(.vertical, 2)
    }

    /// Message for a contact, Add contact for anyone else whose person is known; nothing for this
    /// person's own devices.
    @ViewBuilder
    private var action: some View {
        if busy {
            ProgressView().controlSize(.small)
        } else if !session.isOwnDevice(member), let personId = member.personId {
            if session.contact(for: member) != nil {
                Button("Message") { run { try await session.openDirect(personId); dismiss() } }
                    .buttonStyle(.borderless)
                    .font(theme.font(.body, .semibold))
                    .accessibilityIdentifier("member-message")
            } else {
                Button("Add contact") { run { try await session.addContact(personId: personId) } }
                    .buttonStyle(.borderless)
                    .font(theme.font(.body, .semibold))
                    .accessibilityIdentifier("member-add-contact")
            }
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
