import SwiftUI
import UserNotifications
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// How direct chats and groups notify unless a room has its own level, and whether reactions
/// notify, on every device of the person. Above them, what the system allows: when it blocks
/// Buccanet's notifications, no setting here brings them back, so the screen says so and opens
/// the system's settings.
struct NotificationSettingsView: View {
    @Environment(Session.self) private var session
    @Environment(\.scenePhase) private var phase
    @State private var system: UNAuthorizationStatus?

    var body: some View {
        GroupedList {
            SystemNotificationsSection(status: system) { Task { await allow() } }
            if let defaults = session.notificationDefaults {
                levels("Direct chats", \.direct, defaults, identifier: "defaults-direct")
                levels("Groups", \.groups, defaults, identifier: "defaults-groups")
                Section {
                    Toggle("Reactions", isOn: Binding(
                        get: { defaults.reactions },
                        set: { on in change(defaults) { $0.reactions = on } }
                    ))
                    .accessibilityIdentifier("defaults-reactions")
                } footer: {
                    SectionFooter("A reaction to your message notifies you in rooms that notify every message.")
                }
                .themedRows()
            }
        }
        .themedList()
        .themedTitle("Notifications")
        .task { await readSystem() }
        .task { await session.refreshNotificationDefaults() }
        .onChange(of: phase) { if phase == .active { Task { await readSystem() } } }
    }

    private func levels(
        _ title: LocalizedStringResource, _ key: WritableKeyPath<NotificationDefaults, NotificationLevel>,
        _ defaults: NotificationDefaults, identifier: String
    ) -> some View {
        Section {
            ForEach(NotificationLevels.all, id: \.self) { level in
                NotificationLevelRow(
                    label: NotificationLevels.label(level), selected: defaults[keyPath: key] == level,
                    identifier: "\(identifier)-\(NotificationLevels.label(level))"
                ) {
                    change(defaults) { $0[keyPath: key] = level }
                }
            }
        } header: {
            SectionTitle(title)
        } footer: {
            SectionFooter("Rooms with a level of their own keep it.")
        }
        .themedRows()
    }

    private func change(_ current: NotificationDefaults, _ edit: (inout NotificationDefaults) -> Void) {
        var next = current
        edit(&next)
        Task { await session.setNotificationDefaults(next) }
    }

    private func readSystem() async {
        system = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    private func allow() async {
        if system == .notDetermined, await session.alerts?.requestPermission() == true { session.registerForPushes() }
        await readSystem()
        if system == .denied { SystemNotificationsSection.openSystemSettings() }
    }
}

/// What the system allows Buccanet, apart from the app's own settings: nothing when notifications
/// are allowed, a way to allow them otherwise.
private struct SystemNotificationsSection: View {
    let status: UNAuthorizationStatus?
    let allow: () -> Void

    var body: some View {
        if let wording {
            Section {
                Button(action: allow) { RowLabel(wording.button, systemImage: "bell.badge") }
                    .rowButton()
                    .accessibilityIdentifier("system-notifications")
            } footer: {
                SectionFooter(wording.footer)
            }
            .themedRows()
        }
    }

    private var wording: (button: LocalizedStringResource, footer: LocalizedStringResource)? {
        switch status {
        case .denied:
            ("Open system settings", "The system blocks notifications from Buccanet. The settings below apply once you allow them there.")
        case .notDetermined:
            ("Allow notifications", "Buccanet has not asked to notify you yet.")
        default:
            nil
        }
    }

    static func openSystemSettings() {
        #if os(iOS)
        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { UIApplication.shared.open(url) }
        #else
        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") { NSWorkspace.shared.open(url) }
        #endif
    }
}

/// One notification level to choose, marked when chosen.
struct NotificationLevelRow: View {
    @Environment(\.theme) private var theme
    let label: String
    let selected: Bool
    var identifier: String?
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
        .accessibilityIdentifier(identifier ?? "notifications-\(label)")
    }
}
