import SwiftUI

struct RootView: View {
    @Environment(Session.self) private var session

    var body: some View {
        switch session.status {
        case .loading:
            ProgressView("Opening your device")
        case .needsDevice:
            OnboardingView()
        case .ready:
            RoomListView()
        case let .failed(reason):
            ContentUnavailableView {
                Label("This device could not be opened", systemImage: "lock.trianglebadge.exclamationmark")
            } description: {
                Text(reason)
            } actions: {
                Button("Try again") { Task { await session.boot() } }.buttonStyle(.borderedProminent)
            }
        }
    }
}
