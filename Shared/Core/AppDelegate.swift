import OSLog
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// Holds the session for the app's lifetime and hands it the push token Apple gives this install,
/// so the relay can wake a closed app (`Session+Push.swift`).
@MainActor
final class AppDelegate: NSObject {
    let session = Session()
    private let log = Logger(subsystem: "chat.buccanet", category: "push")

    fileprivate func registered(_ token: Data) {
        Task { await session.pushTokenArrived(token) }
    }

    fileprivate func failed(_ error: Error) {
        log.error("no push token: \(error.localizedDescription)")
    }
}

#if os(iOS)
extension AppDelegate: UIApplicationDelegate {
    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        registered(deviceToken)
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        failed(error)
    }
}
#else
extension AppDelegate: NSApplicationDelegate {
    func application(_ application: NSApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        registered(deviceToken)
    }

    func application(_ application: NSApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        failed(error)
    }
}
#endif
