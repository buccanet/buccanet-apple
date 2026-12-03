import Foundation

/// The moments the app shows: the core writes them in RFC 3339, with or without fractions of a second.
enum MessageTime {
    private static let fractional = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
    private static let whole = Date.ISO8601FormatStyle()

    static func date(_ at: String) -> Date? {
        (try? fractional.parse(at)) ?? (try? whole.parse(at))
    }

    /// The time of day as the device's locale writes it; Terminal always writes 24 hours.
    static func clock(_ at: String, twentyFour: Bool) -> String {
        guard let date = date(at) else { return "" }
        if twentyFour {
            return date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
        }
        return date.formatted(date: .omitted, time: .shortened)
    }

    /// The day a moment falls on, in the device's calendar.
    static func day(_ at: String, calendar: Calendar = .current) -> Date? {
        date(at).map { calendar.startOfDay(for: $0) }
    }

    /// A day separator in a conversation: Today, Yesterday, or the date.
    static func dayLabel(_ day: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        if calendar.isDate(day, inSameDayAs: now) { return "Today" }
        if calendar.isDateInYesterday(day) { return "Yesterday" }
        let sameYear = calendar.component(.year, from: day) == calendar.component(.year, from: now)
        return sameYear
            ? day.formatted(.dateTime.weekday(.wide).day().month(.wide))
            : day.formatted(.dateTime.day().month(.wide).year())
    }

    /// The time a room row shows: the clock for today, then Yesterday, the weekday within a week, then the date.
    static func listTime(_ at: String, twentyFour: Bool, now: Date = .now, calendar: Calendar = .current) -> String {
        guard let date = date(at) else { return "" }
        if calendar.isDate(date, inSameDayAs: now) { return clock(at, twentyFour: twentyFour) }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        if let weekAgo = calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: now)), date >= weekAgo {
            return date.formatted(.dateTime.weekday(.abbreviated))
        }
        return date.formatted(.dateTime.day().month(.abbreviated))
    }
}
