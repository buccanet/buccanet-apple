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

    /// Asked once the device is ready; the system remembers the answer.
    func requestPermission() async {
        _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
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

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let roomId = response.notification.request.content.userInfo[Self.roomKey] as? String else { return }
        await MainActor.run { session?.show(roomId: roomId) }
    }
}
