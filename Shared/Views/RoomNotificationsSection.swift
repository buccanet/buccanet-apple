import SwiftUI

/// How often a room notifies this device, its closed app included; the relay keeps to it for each wake.
struct RoomNotificationsSection: View {
    @Environment(Session.self) private var session
    let roomId: String
    @State private var error: String?

    private static let levels: [(NotificationLevel, String)] = [
        (.every, String(localized: "Every message")),
        (.tenMinutes, String(localized: "At most one every 10 minutes")),
        (.hourly, String(localized: "At most one an hour")),
        (.off, String(localized: "Off")),
    ]

    var body: some View {
        let current = session.rooms.first { $0.roomId == roomId }?.notifications ?? .every
        Section {
            ForEach(Self.levels, id: \.1) { level, label in
                LevelRow(label: label, selected: level == current) { choose(level) }
            }
            if let error { ErrorText(error) }
        } header: {
            SectionTitle("Notifications")
        }
        .themedRows()
    }

    private func choose(_ level: NotificationLevel) {
        Task {
            do {
                try await session.setRoomNotifications(roomId, level)
                error = nil
            } catch {
                self.error = ErrorWording.message(for: error)
            }
        }
    }
}

private struct LevelRow: View {
    @Environment(\.theme) private var theme
    let label: String
    let selected: Bool
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            HStack(spacing: Space.md) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(theme.level(.title, .regular))
                    .foregroundStyle(selected ? theme.palette.tint : theme.palette.outline)
                Text(label).font(theme.level(.body)).foregroundStyle(theme.palette.ink)
                Spacer(minLength: Space.sm)
            }
            .padding(.vertical, Space.xs)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
        .accessibilityIdentifier("notifications-\(label)")
    }
}
