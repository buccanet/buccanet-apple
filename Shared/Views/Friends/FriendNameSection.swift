import SwiftUI

/// Share my name: a one time name such as @funnyMonkey, made on demand, shown large with its
/// countdown, and handed out with Copy and the share sheet. Once it expires, New name makes another.
struct FriendNameSection: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    @State private var handle: Handle?
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        Section {
            if let handle, let expiry = FriendNames.expiry(handle.expiresAt) {
                LiveName(name: handle.name, expiry: expiry, busy: busy, renew: create)
            } else {
                Text("Get a name such as @funnyMonkey to say aloud or send. It adds you once, within 10 minutes.")
                    .font(theme.level(.secondary))
                    .foregroundStyle(theme.palette.muted)
                Button(action: create) { RowLabel("Share my name", systemImage: "at", busy: busy) }
                    .rowButton()
                    .disabled(busy)
                    .accessibilityIdentifier("create-friend-name")
            }
            if let error { ErrorText(error).accessibilityIdentifier("friend-name-error") }
        } header: {
            SectionTitle("Tell a friend")
        }
        .themedRows()
    }

    private func create() {
        busy = true
        Task {
            do {
                handle = try await session.createHandle()
                error = nil
            } catch {
                self.error = ErrorWording.message(for: error)
            }
            busy = false
        }
    }
}

/// The name in large type with the time it has left, Copy and Share; once expired, the name
/// dimmed with New name.
private struct LiveName: View {
    @Environment(\.theme) private var theme
    let name: String
    let expiry: Date
    let busy: Bool
    let renew: () -> Void
    @State private var copied = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let left = FriendNames.timeLeft(until: expiry, now: context.date)
            VStack(alignment: .leading, spacing: Space.sm) {
                Text(name)
                    .font(Theme.mono(.largeTitle, .bold))
                    .foregroundStyle(left == nil ? theme.palette.muted : theme.palette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .textSelection(.enabled)
                    .accessibilityIdentifier("friend-name")
                if let left { live(left) } else { expired }
            }
            .padding(.vertical, Space.sm)
        }
    }

    @ViewBuilder
    private func live(_ left: String) -> some View {
        Text("Expires in \(left)")
            .font(theme.level(.secondary, .semibold))
            .monospacedDigit()
            .foregroundStyle(theme.palette.ink)
            .accessibilityIdentifier("friend-name-countdown")
        Text("It works once, for 10 minutes. The first person who enters it adds you as a contact.")
            .font(theme.level(.secondary))
            .foregroundStyle(theme.palette.muted)
        HStack(spacing: Space.xl) {
            Button { copy() } label: { RowLabel(copied ? "Copied" : "Copy", systemImage: "doc.on.doc") }
                .sharedRowButton()
                .accessibilityIdentifier("copy-friend-name")
            ShareLink(item: FriendNames.shareText(name)) { RowLabel("Share", systemImage: "square.and.arrow.up") }
                .sharedRowButton()
                .accessibilityIdentifier("share-friend-name")
        }
    }

    private func copy() {
        Clipboard.copy(name)
        copied = true
    }

    @ViewBuilder
    private var expired: some View {
        Text("This name expired. A new one works for another 10 minutes.")
            .font(theme.level(.secondary))
            .foregroundStyle(theme.palette.muted)
        Button(action: renew) { RowLabel("New name", systemImage: "arrow.clockwise", busy: busy) }
            .sharedRowButton()
            .disabled(busy)
            .accessibilityIdentifier("new-friend-name")
    }
}
