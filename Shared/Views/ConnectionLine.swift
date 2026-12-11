#if os(iOS)
import SwiftUI

/// A quiet line over the iPhone's room list while the relay is out of reach: Offline without a
/// network, Connecting while the app reaches the relay. It waits a moment before it shows, so a
/// launch or a short drop that heals by itself never flashes it. The Mac says the same in the
/// window's subtitle.
struct ConnectionLine: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    @State private var shown: ConnectionState = .live

    private static let delay = Duration.milliseconds(1500)

    var body: some View {
        Group {
            if let label = shown.label {
                HStack(spacing: Space.sm) {
                    if shown == .connecting { ProgressView().controlSize(.mini) }
                    Text(label).font(theme.level(.meta, .semibold))
                }
                .foregroundStyle(theme.palette.muted)
                .padding(.vertical, Space.xs)
                .frame(maxWidth: .infinity)
                .background(theme.palette.listGround ?? theme.palette.ground)
                .transition(.move(edge: .top).combined(with: .opacity))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("connection-state")
            }
        }
        .animation(Motion.context, value: shown)
        .task(id: session.connection) {
            let state = session.connection
            if state != .live { try? await Task.sleep(for: Self.delay) }
            if !Task.isCancelled { shown = state }
        }
    }
}
#endif
