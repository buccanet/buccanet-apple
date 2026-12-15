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
                    VStack(alignment: .leading, spacing: Space.sm) {
                        HStack(spacing: Space.md) {
                            Avatar(face: Face(invitation), size: 40)
                            // The Mac's sidebar keeps rows to one line unless told otherwise.
                            Text(Self.describe(invitation))
                                .font(theme.level(.body))
                                .foregroundStyle(theme.palette.ink)
                                .lineLimit(nil)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        HStack(spacing: Space.sm) {
                            QuietButton(title: "Decline") { answer(invitation, accept: false) }
                                .accessibilityIdentifier("decline-invitation")
                            ActionButton(title: "Accept") { answer(invitation, accept: true) }
                                .accessibilityIdentifier("accept-invitation")
                        }
                        .padding(.leading, 52)
                    }
                    .padding(.vertical, Space.xs)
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
        if invitation.direct { return String(localized: "\(invitation.name) invites you to a direct chat") }
        let room = invitation.title ?? String(localized: "a room")
        return String(localized: "\(invitation.name) invites you to \(room)")
    }

    /// An accept that fails for a reason that may pass, such as the network, keeps the invitation
    /// in the core, so the person accepts it again once the reason is gone.
    private func answer(_ invitation: Invitation, accept: Bool) {
        Task {
            do {
                try await session.answer(invitation, accept: accept)
                error = nil
            } catch {
                self.error = ErrorWording.message(for: error)
            }
        }
    }
}

/// What the person reads of an invitation whose room no longer exists.
enum InvitationWording {
    /// The core's codes for an invitation to a room that is gone.
    static func gone(_ error: Error) -> Bool {
        guard case let BuccanetError.Failed(_, code) = error else { return false }
        return code == "invite_expired" || code == "not_found"
    }

    static func goneSentence(_ invitation: Invitation) -> String {
        invitation.direct ? String(localized: "This chat no longer exists.") : String(localized: "This room no longer exists.")
    }
}
