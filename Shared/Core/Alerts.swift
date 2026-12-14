import Foundation
import UserNotifications

/// System notifications for what needs the person: a join request, or messages while their room
/// is out of sight. Each room keeps one notification, replaced as messages arrive with the latest
/// lines, and grouped by room. A room's notification offers Reply, which sends through the outbox
/// as the composer does; a locked room's says only New message and offers nothing. Opening one
/// shows its room.
@MainActor
final class Alerts: NSObject, UNUserNotificationCenterDelegate {
    private weak var session: Session?
    private let center = UNUserNotificationCenter.current()
    private nonisolated static let roomKey = "roomId"
    private nonisolated static let replyAction = "reply"
    /// The category of a room's messages, with Reply, and of a locked room's, without.
    nonisolated static let messageCategory = "message"
    nonisolated static let lockedCategory = "locked"
    /// The lines a room's notification shows, newest last.
    private static let linesKept = 4
    private var lines: [String: [String]] = [:]
    /// Replies sent from a notification, waiting for the relay to take them or refuse them.
    private var replies: [String: CheckedContinuation<Delivery?, Never>] = [:]
    /// How the relay answered texts nobody waited for yet, as a reply that it took before its wait began.
    private var answered: [String: Delivery] = [:]

    init(session: Session) {
        self.session = session
        super.init()
        center.delegate = self
        let reply = UNTextInputNotificationAction(
            identifier: Self.replyAction, title: String(localized: "Reply"), options: [],
            textInputButtonTitle: String(localized: "Send"), textInputPlaceholder: String(localized: "Message")
        )
        center.setNotificationCategories([
            UNNotificationCategory(identifier: Self.messageCategory, actions: [reply], intentIdentifiers: []),
            UNNotificationCategory(identifier: Self.lockedCategory, actions: [], intentIdentifiers: []),
        ])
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

    /// The room's one notification, now holding this line under the room's title. A locked room's
    /// shows no title, no line and no Reply.
    func postMessage(_ line: String, title: String, roomId: String, locked: Bool) {
        if !locked { lines[roomId] = Array((lines[roomId, default: []] + [line]).suffix(Self.linesKept)) }
        let content = Self.messageContent(lines[roomId, default: []], title: title, roomId: roomId, locked: locked)
        center.add(UNNotificationRequest(identifier: roomId, content: content, trigger: nil))
    }

    /// What the room's notification holds: its title over its latest lines, with Reply; a locked
    /// room's says "New message" alone. One notification per room, under the room's id.
    nonisolated static func messageContent(_ shown: [String], title: String, roomId: String, locked: Bool) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.sound = .default
        content.threadIdentifier = roomId
        content.userInfo = [roomKey: roomId]
        if locked {
            content.body = String(localized: "New message")
            content.categoryIdentifier = lockedCategory
        } else {
            content.title = title
            content.body = shown.joined(separator: "\n")
            content.categoryIdentifier = messageCategory
        }
        return content
    }

    func clear(id: String) {
        center.removeDeliveredNotifications(withIdentifiers: [id])
    }

    /// Takes down a room's notifications: its messages, under the room's id, and its reactions,
    /// under `<room>/reaction/<message>`.
    func clear(roomId: String) {
        lines[roomId] = nil
        Task {
            let delivered = await center.deliveredNotifications()
            let ids = delivered.map(\.request.identifier).filter { $0 == roomId || $0.hasPrefix("\(roomId)/") }
            guard !ids.isEmpty else { return }
            center.removeDeliveredNotifications(withIdentifiers: ids)
        }
    }

    /// Waits until the relay took or refused a reply, as the core's Outgoing events say; nil when
    /// the app has to stop first, and the outbox sends it on the next start.
    func waitForSend(_ messageId: String, within limit: Duration) async -> Delivery? {
        if let delivery = answered.removeValue(forKey: messageId) { return delivery }
        let timer = Task {
            try? await Task.sleep(for: limit)
            self.settle(messageId, nil)
        }
        defer { timer.cancel() }
        return await withCheckedContinuation { replies[messageId] = $0 }
    }

    /// A text of this device moved through the outbox.
    func outgoing(_ message: ChatMessage) {
        guard message.delivery != .pending else { return }
        settle(message.id, message.delivery)
    }

    private func settle(_ messageId: String, _ delivery: Delivery?) {
        if let waiting = replies.removeValue(forKey: messageId) {
            waiting.resume(returning: delivery)
        } else if let delivery {
            // Kept briefly for a reply whose wait has not begun; older answers go.
            if answered.count > 32 { answered.removeAll() }
            answered[messageId] = delivery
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
        if response.actionIdentifier == Self.replyAction, let reply = response as? UNTextInputNotificationResponse {
            let text = reply.userText
            await session?.replyFromNotification(text, roomId: roomId)
            return
        }
        await MainActor.run { session?.show(roomId: roomId) }
    }
}
