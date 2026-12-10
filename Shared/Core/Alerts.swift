import Foundation
import UserNotifications

/// System notifications for what needs the person: a join request, or a message while its room
/// is out of sight. Opening one shows its room.
@MainActor
final class Alerts: NSObject, UNUserNotificationCenterDelegate {
    private weak var session: Session?
    private let center = UNUserNotificationCenter.current()
    private nonisolated static let roomKey = "roomId"

    init(session: Session) {
        self.session = session
        super.init()
        center.delegate = self
    }

    /// Asked once the device is ready; the system remembers the answer. True when alerts may show.
    func requestPermission() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    func post(title: String, body: String, roomId: String, id: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.threadIdentifier = roomId
        content.userInfo = [Self.roomKey: roomId]
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
    }

    func clear(id: String) {
        center.removeDeliveredNotifications(withIdentifiers: [id])
    }

    /// Takes down a room's message alerts, whose identifiers read `<room>/<seq>`.
    func clear(roomId: String) {
        Task {
            let delivered = await center.deliveredNotifications()
            let ids = delivered.map(\.request.identifier).filter { $0.hasPrefix("\(roomId)/") }
            center.removeDeliveredNotifications(withIdentifiers: ids)
        }
    }

    /// The app in front shows its own decrypted alert, so the generic one a push brings stays hidden.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        notification.request.trigger is UNPushNotificationTrigger ? [] : [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let roomId = response.notification.request.content.userInfo[Self.roomKey] as? String else { return }
        await MainActor.run { session?.show(roomId: roomId) }
    }
}
