import SwiftUI

/// A member in the room details: face, name, admin badge and verified mark, what its device is
/// doing, and the quick actions; a tap opens the member.
struct MemberRow: View {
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
    let open: () -> Void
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
                    if member.admin { AdminBadge() }
                    if member.verified { VerifiedMark() }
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
        .contentShape(Rectangle())
        .onTapGesture(perform: open)
        .accessibilityAction(named: "Open", open)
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
            Button { run { try await session.openDirect(personId); dismiss() } } label: { Image(systemName: "bubble.left") }
                .buttonStyle(.borderless)
                .font(theme.level(.heading))
                .frame(minWidth: Size.touch, minHeight: Size.touch)
                .accessibilityLabel("Message")
                .accessibilityIdentifier("member-message")
        } else {
            Button { run { try await session.addContact(personId: personId) } } label: { Image(systemName: "person.badge.plus") }
                .buttonStyle(.borderless)
                .font(theme.level(.heading))
                .frame(minWidth: Size.touch, minHeight: Size.touch)
                .accessibilityLabel("Add contact")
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
