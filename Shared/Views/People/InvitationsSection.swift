import SwiftUI

/// Invitations from people who are no contact yet: each waits until the person answers.
struct InvitationsSection: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    @State private var error: String?

    var body: some View {
        if !session.invitations.isEmpty {
            Section {
                ForEach(session.invitations, id: \.letterId) { invitation in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 12) {
                            Avatar(face: Face(invitation), size: 40)
                            Text(Self.describe(invitation)).font(theme.font(.body)).foregroundStyle(theme.palette.ink)
                        }
                        HStack(spacing: 8) {
                            QuietButton(title: "Decline") { answer(invitation, accept: false) }
                                .accessibilityIdentifier("decline-invitation")
                            ActionButton(title: "Accept") { answer(invitation, accept: true) }
                                .accessibilityIdentifier("accept-invitation")
                        }
                        .padding(.leading, 52)
                    }
                    .padding(.vertical, 4)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("invitation")
                }
                if let error { ErrorText(error) }
            } header: {
                SectionTitle("Invitations")
            }
            .themedRows()
        }
    }

    static func describe(_ invitation: Invitation) -> String {
        if invitation.direct { return "\(invitation.name) invites you to a direct chat" }
        return "\(invitation.name) invites you to \(invitation.title ?? "a room")"
    }

    private func answer(_ invitation: Invitation, accept: Bool) {
        Task {
            do { try await session.answer(invitation, accept: accept) } catch { self.error = ErrorWording.message(for: error) }
        }
    }
}
