import SwiftUI

/// In place of the composer when only admins write in the room.
struct ReadOnlyFooter: View {
    @Environment(\.theme) private var theme

    var body: some View {
        Text("Only admins can send messages. To answer one, choose Reply privately in its menu.")
            .multilineTextAlignment(.center)
            .padding(.horizontal, Space.lg)
            .font(theme.level(.secondary))
            .foregroundStyle(theme.palette.muted)
            .frame(maxWidth: .infinity, minHeight: Size.touch)
            .padding(.vertical, Space.sm)
            .background(theme.palette.ground)
            .overlay(alignment: .top) { Rectangle().fill(theme.palette.separator).frame(height: 1) }
            .accessibilityIdentifier("read-only-footer")
    }
}

/// In place of the composer in a direct chat the other person deleted: what was sent stays, and
/// New chat starts a fresh chat with the same person.
struct PeerLeftFooter: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let room: RoomInfo
    @State private var busy = false

    var body: some View {
        VStack(spacing: Space.sm) {
            Text("\(room.name ?? String(localized: "The other person")) left this chat. Messages here no longer reach them.")
                .multilineTextAlignment(.center)
                .font(theme.level(.secondary))
                .foregroundStyle(theme.palette.muted)
            if let peer = room.peer {
                ActionButton(title: "New chat", systemImage: "square.and.pencil", busy: busy) { start(with: peer) }
                    .accessibilityIdentifier("peer-left-new-chat")
            }
        }
        .padding(.horizontal, Space.lg)
        .frame(maxWidth: .infinity, minHeight: Size.touch)
        .padding(.vertical, Space.sm)
        .background(theme.palette.ground)
        .overlay(alignment: .top) { Rectangle().fill(theme.palette.separator).frame(height: 1) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("peer-left-footer")
    }

    private func start(with person: String) {
        busy = true
        Task {
            do { try await session.openDirect(person) } catch { session.notice = ErrorWording.message(for: error) }
            busy = false
        }
    }
}
