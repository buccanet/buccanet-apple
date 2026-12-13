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
    /// The notification delegate is in place before launch ends, so a reply typed in a
    /// notification reaches the app even when that reply launched it.
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        session.prepareAlerts()
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        registered(deviceToken)
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        failed(error)
    }
}
#else
extension AppDelegate: NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        session.prepareAlerts()
        TestWindowPlacement.install()
    }

    /// The app stays open with its window closed, so it keeps its rooms' alerts; the Window menu
    /// and the File menu open the window again (`MainCommands`).
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func application(_ application: NSApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        registered(deviceToken)
    }

    func application(_ application: NSApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        failed(error)
    }
}
#endif
