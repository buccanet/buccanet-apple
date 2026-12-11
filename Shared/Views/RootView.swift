import SwiftUI

struct RootView: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme

    var body: some View {
        switch session.status {
        case .loading:
            VStack(spacing: Space.md) {
                Wordmark()
                ProgressView("Opening your device")
                    .font(theme.level(.secondary))
                    .foregroundStyle(theme.palette.muted)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(theme.palette.ground)
        case .needsDevice:
            OnboardingView()
        case .ready:
            RoomListView()
        case let .failed(message):
            ContentUnavailableView {
                Label("This device could not be opened", systemImage: "lock.trianglebadge.exclamationmark")
                    .font(theme.level(.title))
                    .foregroundStyle(theme.palette.ink)
            } description: {
                Text(message).font(theme.level(.body)).foregroundStyle(theme.palette.muted)
            } actions: {
                ActionButton(title: "Try again") { Task { await session.boot() } }
            }
            .background(theme.palette.ground)
        }
    }
}
