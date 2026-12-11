import SwiftUI

/// Someone waiting to join a room, in a list: the avatar, who asks and who can answer, and the
/// admin's two answers under it.
struct JoinRequestRow: View {
    let request: PendingJoin
    /// The room's name, shown when the row sits outside the room.
    var roomName: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            HStack(spacing: Space.md) {
                Avatar(face: Face(request), size: 40)
                JoinContext(request: request, roomName: roomName, emphasis: false)
            }
            JoinAnswers(request: request).padding(.leading, 52)
        }
        .padding(.vertical, Space.xs)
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
        VStack(alignment: .leading, spacing: Space.xs / 2) {
            Text(verbatim: roomName.map { String(localized: "\(request.name) would like to join \($0)") }
                ?? String(localized: "\(request.name) would like to join"))
                .font(emphasis ? theme.level(.heading) : theme.level(.body, .semibold))
                .foregroundStyle(theme.palette.ink)
            Text(session.waitingLine(request))
                .font(theme.level(.secondary))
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
        VStack(alignment: .leading, spacing: Space.sm) {
            HStack(spacing: Space.sm) {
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
