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
    }

    /// Silences a member of a room, or hears it again, on all of the person's devices.
    func setMemberSilenced(_ member: MemberInfo, in roomId: String, _ silenced: Bool) async throws {
        try await client?.setMemberSilenced(roomId: roomId, deviceId: member.deviceId, silenced: silenced)
    }
}
