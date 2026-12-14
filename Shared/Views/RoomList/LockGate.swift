import SwiftUI

/// Stands in front of a locked room: the conversation shows only once the system checked the
/// person, and a cover hides it whenever the app leaves the front, so the app switcher's snapshot
/// shows nothing of it. Opening the room asks for the check at once.
struct LockGate<Content: View>: View {
    @Environment(RoomLocks.self) private var locks
    @Environment(\.scenePhase) private var phase
    let room: RoomInfo
    @ViewBuilder let content: () -> Content
    @State private var outcome: RoomLocks.Outcome?

    var body: some View {
        Group {
            if locks.isOpen(room) {
                content()
                    .overlay { if room.locked && phase != .active { LockedCover(outcome: nil, unlock: nil) } }
            } else {
                LockedCover(outcome: outcome) { Task { await unlock() } }
                    .task(id: room.roomId) { await unlock() }
            }
        }
    }

    private func unlock() async {
        outcome = nil
        outcome = await locks.unlock(room)
    }
}

/// What a locked room shows in place of its messages.
private struct LockedCover: View {
    @Environment(\.theme) private var theme
    let outcome: RoomLocks.Outcome?
    let unlock: (() -> Void)?

    var body: some View {
        VStack(spacing: Space.md) {
            Image(systemName: "lock.fill").font(theme.level(.display, .regular)).foregroundStyle(theme.palette.muted)
            Text("This room is locked")
                .font(theme.level(.title))
                .foregroundStyle(theme.palette.ink)
                .accessibilityIdentifier("locked-room")
            if let outcome, let line = LockWording.line(outcome) {
                Text(line)
                    .font(theme.level(.secondary))
                    .foregroundStyle(outcome == .unavailable ? theme.palette.muted : theme.palette.error)
                    .accessibilityIdentifier("lock-outcome")
            }
            if let unlock {
                ActionButton(title: "Unlock", systemImage: "lock.open", action: unlock)
                    .accessibilityIdentifier("unlock-room")
            }
        }
        .multilineTextAlignment(.center)
        .padding(Space.xxl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.palette.ground)
    }
}
