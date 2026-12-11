import SwiftUI

/// The persons this person blocked, each with Unblock. A person that was a contact when blocked is
/// one again once unblocked.
struct BlockedSection: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let failed: (String?) -> Void

    var body: some View {
        if !session.blocked.isEmpty {
            Section {
                ForEach(session.blocked, id: \.personId) { person in
                    BlockedRow(person: person) { unblock(person) }
                }
            } header: {
                SectionTitle("Blocked")
            } footer: {
                SectionFooter("Your devices delete the invitations of a blocked person on arrival.")
            }
            .themedRows()
        }
    }

    private func unblock(_ person: Contact) {
        Task {
            do { try await session.unblock(person); failed(nil) } catch { failed(ErrorWording.message(for: error)) }
        }
    }
}

private struct BlockedRow: View {
    @Environment(\.theme) private var theme
    let person: Contact
    let unblock: () -> Void

    var body: some View {
        HStack(spacing: Space.md) {
            Avatar(face: Face(person), size: 40)
            HStack(spacing: Space.sm) {
                Text(person.name).font(theme.level(.body, .semibold)).foregroundStyle(theme.palette.ink).lineLimit(1)
                if person.kind == .agent { AiLabel() }
            }
            Spacer(minLength: Space.sm)
            Button(action: unblock) { RowLabel("Unblock") }
                .sharedRowButton()
                .accessibilityIdentifier("unblock-contact")
        }
        .padding(.vertical, Space.xs / 2)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("blocked-contact")
    }
}
