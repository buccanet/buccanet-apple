import Foundation

/// A person someone is about to report: who, the room it happens in, and the messages quoted.
/// `subject` is the person id, or the device id of a member whose person this device never learned.
struct ReportTarget: Identifiable {
    let subject: String
    /// The person behind the subject, which Also block needs.
    let personId: String?
    let name: String
    let roomId: String?
    let messages: [ChatMessage]

    var id: String { ([subject] + messages.map { String($0.seq) }).joined(separator: ":") }
}

/// The pure rules of a report: the reasons offered, the targets each screen reports, and the
/// report the core takes.
enum Reporting {
    /// The reasons in the order the sheet lists them, with their titles.
    static let reasons: [(reason: ReportReason, title: String)] = [
        (.spam, String(localized: "Spam")),
        (.harassment, String(localized: "Harassment or bullying")),
        (.sexualContent, String(localized: "Sexual content")),
        (.violence, String(localized: "Violence or threats")),
        (.illegalContent, String(localized: "Illegal content")),
        (.other, String(localized: "Something else")),
    ]

    /// The core keeps 2,000 characters of the reporter's words.
    static let detailsLimit = 2000

    static func target(_ contact: Contact) -> ReportTarget {
        ReportTarget(subject: contact.personId, personId: contact.personId, name: contact.name, roomId: nil, messages: [])
    }

    static func target(_ member: MemberInfo, in room: RoomInfo) -> ReportTarget {
        ReportTarget(
            subject: member.personId ?? member.deviceId, personId: member.personId, name: member.name,
            roomId: room.roomId, messages: []
        )
    }

    /// A message to report, from a member of the room; nil for a message the device could not
    /// read, or whose author left the room, since the core quotes neither.
    static func target(_ message: ChatMessage, in room: RoomInfo) -> ReportTarget? {
        guard !message.own, !message.unreadable,
              let member = room.members.first(where: { $0.deviceId == message.senderDeviceId }) else { return nil }
        return ReportTarget(
            subject: member.personId ?? member.deviceId, personId: member.personId, name: member.name,
            roomId: room.roomId, messages: [message]
        )
    }

    /// The report the core files: the details trimmed, and left out when empty.
    static func report(_ target: ReportTarget, reason: ReportReason, details: String) -> Report {
        let words = String(details.trimmingCharacters(in: .whitespacesAndNewlines).prefix(detailsLimit))
        return Report(
            roomId: target.roomId, subject: target.subject, reason: reason,
            details: words.isEmpty ? nil : words, messageSeqs: target.messages.map(\.seq)
        )
    }

    /// The notice once the report left, and the block after it when the person asked for one.
    static func sentNotice(name: String, blocked: Bool) -> String {
        blocked
            ? String(localized: "Report sent. \(name) is blocked. The Buccanet maintainers review it within 24 hours.")
            : String(localized: "Report sent. The Buccanet maintainers review it within 24 hours.")
    }
}
