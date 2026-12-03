import SwiftUI

/// Someone waiting to join a room, with the admin's two answers. The buttons wait for the relay,
/// so they turn into a spinner until it answers.
struct JoinRequestRow: View {
    @Environment(Session.self) private var session
    let request: PendingJoin
    /// The room's name, shown when the row sits outside the room.
    var roomName: String?
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Avatar(name: request.name, kind: request.kind, size: 28)
                Text(roomName.map { "\(request.name) asks to join \($0)" } ?? request.name).font(.subheadline)
                Spacer()
                if busy {
                    ProgressView().controlSize(.small)
                } else {
                    Button("Let in") { decide(approve: true) }
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("let-in")
                    Button("Decline") { decide(approve: false) }
                        .buttonStyle(.bordered)
                }
            }
            if let error { Text(error).font(.caption).foregroundStyle(.red) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("join-request")
    }

    private func decide(approve: Bool) {
        busy = true
        Task {
            do { try await session.decide(request, approve: approve) } catch { self.error = error.localizedDescription }
            busy = false
        }
    }
}
