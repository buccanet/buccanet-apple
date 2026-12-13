import SwiftUI

/// The room's invite links that still work, for its admin: each with when it expires and Revoke,
/// after which the link leads nowhere and whoever opens it reads that it expired or was revoked.
struct InviteLinksSection: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let room: RoomInfo
    @State private var links: [InviteLinkInfo] = []
    @State private var revoking: InviteLinkInfo?

    var body: some View {
        Section {
            ForEach(links, id: \.inviteId) { link in
                HStack(spacing: Space.md) {
                    VStack(alignment: .leading, spacing: Space.xs / 2) {
                        Text(verbatim: link.link).font(theme.level(.secondary)).foregroundStyle(theme.palette.ink).lineLimit(1).truncationMode(.middle)
                        Text(verbatim: InviteLinkWording.expiry(link.expiresAt)).font(theme.level(.meta)).foregroundStyle(theme.palette.muted)
                    }
                    Spacer(minLength: Space.sm)
                    Button("Revoke", role: .destructive) { revoking = link }
                        .buttonStyle(.plain)
                        .foregroundStyle(theme.palette.error)
                        .accessibilityIdentifier("revoke-invite")
                }
            }
        } header: {
            SectionTitle("Invite links")
        } footer: {
            SectionFooter(links.isEmpty ? "No invite link of this device works now." : "Whoever opens a revoked link reads that it expired or was revoked.")
        }
        .themedRows()
        .task(id: room.roomId) { links = await session.inviteLinks(room.roomId) }
        .confirmationDialog("Revoke this link?", isPresented: Binding(get: { revoking != nil }, set: { if !$0 { revoking = nil } }), titleVisibility: .visible) {
            Button("Revoke", role: .destructive) { if let revoking { revoke(revoking) } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("People who have it can no longer ask to join with it.")
        }
    }

    private func revoke(_ link: InviteLinkInfo) {
        Task {
            await session.revokeInvite(link.inviteId, in: room.roomId)
            links = await session.inviteLinks(room.roomId)
        }
    }
}

/// When an invite link stops working, in the person's words.
enum InviteLinkWording {
    static func expiry(_ at: String, now: Date = .now) -> String {
        guard let date = MessageTime.date(at) else { return "" }
        let left = RelativeDateTimeFormatter().localizedString(for: date, relativeTo: now)
        return String(localized: "Expires \(left)")
    }
}
