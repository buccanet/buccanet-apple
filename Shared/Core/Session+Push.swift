import Foundation
import OSLog
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// Push and the person's notification choices. Apple gives this install a token; the core seals it
/// into the wake handles it leaves with the relay. A closed app then receives a generic alert, and
/// opening the app shows what arrived.
extension Session {
    /// The Info.plist key that says which of Apple's push environments this build's entitlement names.
    private static let pushEnvironmentKey = "BuccanetPushEnvironment"

    /// Development builds take Apple's sandbox pushes; App Store builds the production ones.
    private static var pushPlatform: Platform {
        Bundle.main.object(forInfoDictionaryKey: pushEnvironmentKey) as? String == "production" ? .apns : .apnsSandbox
    }

    /// Asks Apple for this install's push token, once the person allowed notifications.
    func registerForPushes() {
        #if os(iOS)
        UIApplication.shared.registerForRemoteNotifications()
        #else
        NSApplication.shared.registerForRemoteNotifications()
        #endif
    }

    /// Apple gave or changed the token; the core seals its wake handles again when it changed.
    func pushTokenArrived(_ token: Data) async {
        guard let client else { return }
        let hex = token.map { String(format: "%02x", $0) }.joined()
        do {
            try await client.setPushToken(platform: Self.pushPlatform, token: hex)
        } catch {
            Logger(subsystem: "chat.buccanet", category: "push").error("the wake handles were not registered: \(error.localizedDescription)")
        }
    }

    func setRoomNotifications(_ roomId: String, _ level: NotificationLevel) async throws {
        try await client?.setRoomNotifications(roomId: roomId, level: level)
        await refreshRooms()
    }

    /// Gives a room back to the person's default for its kind.
    func useDefaultNotifications(_ roomId: String) async throws {
        try await client?.resetRoomNotifications(roomId: roomId)
        await refreshRooms()
    }

    /// Reads how direct chats and groups notify by default, and whether reactions do.
    func refreshNotificationDefaults() async {
        notificationDefaults = await client?.notificationDefaults()
    }

    /// Sets the defaults on every device of the person; rooms without a level of their own follow.
    func setNotificationDefaults(_ defaults: NotificationDefaults) async {
        guard let client else { return }
        notificationDefaults = defaults
        do {
            try await client.setNotificationDefaults(defaults: defaults)
        } catch {
            notice = ErrorWording.message(for: error)
        }
        await refreshNotificationDefaults()
        await refreshRooms()
    }

    /// The level a room follows when it has none of its own: the default of direct chats or of groups.
    func defaultLevel(for room: RoomInfo) -> NotificationLevel? {
        guard let defaults = notificationDefaults else { return nil }
        return room.peer != nil ? defaults.direct : defaults.groups
    }

    /// Silences a member of a room, or hears it again, on all of the person's devices.
    func setMemberSilenced(_ member: MemberInfo, in roomId: String, _ silenced: Bool) async throws {
        try await client?.setMemberSilenced(roomId: roomId, deviceId: member.deviceId, silenced: silenced)
    }
}
