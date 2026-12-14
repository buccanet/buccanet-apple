import SwiftUI

/// The rooms this device asked to join, each until an admin lets it in or turns it down.
struct WaitingJoinsSection: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme

    var body: some View {
        if !session.waitingJoins.isEmpty {
            Section {
                ForEach(session.waitingJoins, id: \.requestId) { join in
                    HStack(spacing: Space.md) {
                        Image(systemName: "hourglass")
                            .font(theme.level(.heading))
                            .foregroundStyle(theme.palette.muted)
                            .frame(width: 40, height: 40)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: Space.xs / 2) {
                            Text(verbatim: join.title ?? String(localized: "A room"))
                                .font(theme.level(.body, .semibold))
                                .foregroundStyle(theme.palette.ink)
                            Text("Waiting for an admin to let you in")
                                .font(theme.level(.secondary))
                                .foregroundStyle(theme.palette.muted)
                        }
                    }
                    .padding(.vertical, Space.xs)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("waiting-join")
                }
            } header: {
                SectionTitle("Asked to join")
            }
            .themedRows()
        }
    }
}
