import SwiftUI

/// How often a room notifies this device, its closed app included; the relay keeps to it for each
/// wake. A room without a level of its own follows the person's default for direct chats or
/// groups, shown first as "Default (…)"; a room with its own level can go back with "Use default".
struct RoomNotificationsSection: View {
    @Environment(Session.self) private var session
    let roomId: String
    @State private var error: String?

    var body: some View {
        let room = session.rooms.first { $0.roomId == roomId }
        let current = room?.notifications ?? .every
        let chosen = room?.notificationsChosen ?? false
        Section {
            if let room {
                NotificationLevelRow(
                    label: RoomNotificationWording.defaultRow(RoomNotificationWording.followed(room, defaults: session.notificationDefaults), chosen: chosen),
                    selected: !chosen, identifier: "notifications-default"
                ) { useDefault() }
            }
            ForEach(NotificationLevels.all, id: \.self) { level in
                NotificationLevelRow(label: NotificationLevels.label(level), selected: chosen && level == current) { choose(level) }
            }
            if let error { ErrorText(error) }
        } header: {
            SectionTitle("Notifications")
        }
        .themedRows()
        .task { await session.refreshNotificationDefaults() }
    }

    private func choose(_ level: NotificationLevel) {
        run { try await session.setRoomNotifications(roomId, level) }
    }

    private func useDefault() {
        run { try await session.useDefaultNotifications(roomId) }
    }

    private func run(_ change: @escaping () async throws -> Void) {
        Task {
            do {
                try await change()
                error = nil
            } catch {
                self.error = ErrorWording.message(for: error)
            }
        }
    }
}

/// The words of the row that follows the person's default.
enum RoomNotificationWording {
    /// The level the room would follow. A room without its own level already carries it, as the
    /// core applies it; a room with its own level reads its category's default.
    static func followed(_ room: RoomInfo, defaults: NotificationDefaults?) -> NotificationLevel? {
        if !room.notificationsChosen { return room.notifications }
        guard let defaults else { return nil }
        return room.peer != nil ? defaults.direct : defaults.groups
    }

    static func defaultRow(_ level: NotificationLevel?, chosen: Bool) -> String {
        guard let level else { return chosen ? String(localized: "Use default") : String(localized: "Default") }
        let name = NotificationLevels.label(level)
        return chosen ? String(localized: "Use default (\(name))") : String(localized: "Default (\(name))")
    }
}
