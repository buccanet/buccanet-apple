import SwiftUI

/// Invitations from people who are no contact yet: each waits until the person answers.
struct InvitationsSection: View {
    @Environment(Session.self) private var session
    @State private var error: String?

    var body: some View {
        if !session.invitations.isEmpty {
            Section("Invitations") {
                ForEach(session.invitations, id: \.letterId) { invitation in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 10) {
                            Avatar(name: invitation.name, kind: invitation.kind, size: 28)
                            Text(Self.describe(invitation)).font(.subheadline)
                        }
                        HStack {
                            Button("Accept") { answer(invitation, accept: true) }
                                .buttonStyle(.borderedProminent)
                                .accessibilityIdentifier("accept-invitation")
                            Button("Decline") { answer(invitation, accept: false) }
                                .accessibilityIdentifier("decline-invitation")
                        }
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("invitation")
                }
                if let error { Text(error).font(.caption).foregroundStyle(.red) }
            }
        }
    }

    static func describe(_ invitation: Invitation) -> String {
        if invitation.direct { return "\(invitation.name) invites you to a direct chat" }
        return "\(invitation.name) invites you to \(invitation.title ?? "a room")"
    }

    private func answer(_ invitation: Invitation, accept: Bool) {
        Task {
            do { try await session.answer(invitation, accept: accept) } catch { self.error = error.localizedDescription }
        }
    }
}
