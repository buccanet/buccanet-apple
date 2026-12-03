import SwiftUI

/// Someone waiting to join a room, in a list: the avatar, who asks and who can answer, and the
/// admin's two answers under it.
struct JoinRequestRow: View {
    let request: PendingJoin
    /// The room's name, shown when the row sits outside the room.
    var roomName: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Avatar(face: Face(request), size: 40)
                JoinContext(request: request, roomName: roomName, emphasis: false)
            }
            JoinAnswers(request: request).padding(.leading, 52)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("join-request")
    }
}

/// Who asks to join, and under it who can let them in.
struct JoinContext: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let request: PendingJoin
    var roomName: String?
    /// The conversation's card sets the request in a headline; a list row in body text.
    let emphasis: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(roomName.map { "\(request.name) would like to join \($0)" } ?? "\(request.name) would like to join")
                .font(theme.font(emphasis ? .headline : .body, emphasis ? nil : .semibold))
                .foregroundStyle(theme.palette.ink)
            Text(session.waitingLine(request))
                .font(theme.font(.subheadline))
                .foregroundStyle(theme.palette.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Let them in and Not now. The relay takes a moment, so the answers turn into a spinner until it
/// replies, and a failure stays under them.
struct JoinAnswers: View {
    @Environment(Session.self) private var session
    let request: PendingJoin
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                if busy {
                    ProgressView().controlSize(.small).frame(minHeight: 44)
                } else {
                    QuietButton(title: "Not now") { decide(approve: false) }
                        .accessibilityIdentifier("not-now")
                    ActionButton(title: "Let them in", command: "let in", systemImage: "person.badge.plus") { decide(approve: true) }
                        .accessibilityIdentifier("let-in")
                }
            }
            if let error { ErrorText(error) }
        }
    }

    private func decide(approve: Bool) {
        busy = true
        Task {
            do { try await session.decide(request, approve: approve) } catch { self.error = ErrorWording.message(for: error) }
            busy = false
        }
    }
}
