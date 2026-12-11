import Foundation
import UserNotifications

/// A local reminder before an event the person comes to, keyed by the event's message id: a
/// change of time moves it, a cancellation or a Declined takes it away.
enum EventReminders {
    /// How long before the start the reminder shows.
    static let lead: TimeInterval = 30 * 60

    static func schedule(_ message: ChatMessage) {
        guard let event = message.event else { return }
        let center = UNUserNotificationCenter.current()
        let id = identifier(message.id)
        center.removePendingNotificationRequests(withIdentifiers: [id])
        let coming = message.own || event.mine == .going || event.mine == .maybe
        guard coming, !event.info.cancelled, let start = EventTime.date(event.info.startsAt) else { return }
        let fire = start.addingTimeInterval(-lead)
        guard fire > .now else { return }
        let content = UNMutableNotificationContent()
        content.title = event.info.title
        content.body = String(localized: "Starts at \(start.formatted(date: .omitted, time: .shortened))")
        content.threadIdentifier = message.roomId
        content.userInfo = ["roomId": message.roomId]
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
    }

    static func identifier(_ messageId: String) -> String { "event/\(messageId)" }
}

/// The instants of an event, as RFC 3339 text both ways; shown in the person's time zone.
enum EventTime {
    private static let style = Date.ISO8601FormatStyle(includingFractionalSeconds: false, timeZone: .gmt)

    static func date(_ text: String) -> Date? {
        MessageTime.date(text) ?? (try? style.parse(text))
    }

    static func text(_ date: Date) -> String {
        style.format(date)
    }

    /// When an event takes place, in the person's time zone: the day and start, and the end once set.
    static func span(_ info: EventInfo) -> String {
        guard let start = date(info.startsAt) else { return info.startsAt }
        let day = start.formatted(.dateTime.weekday(.wide).day().month(.wide).hour().minute())
        guard let end = info.endsAt.flatMap(date) else { return day }
        let sameDay = Calendar.current.isDate(start, inSameDayAs: end)
        let until = sameDay ? end.formatted(date: .omitted, time: .shortened) : end.formatted(.dateTime.weekday(.abbreviated).day().month().hour().minute())
        return String(localized: "\(day), until \(until)")
    }
}
