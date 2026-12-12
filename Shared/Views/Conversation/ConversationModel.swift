import Foundation

/// One message as the conversation lays it out. A run is the messages one sender wrote in a row on
/// one day; `day` is set on the message that opens a day, `unreadStart` on the first one the
/// person had not read when the room opened. Either starts a new run.
struct MessageRow: Identifiable {
    let message: ChatMessage
    let firstInRun: Bool
    let day: Date?
    var unreadStart = false

    var id: String { message.id }
}

enum ConversationModel {
    static func rows(_ messages: [ChatMessage], unreadFrom: String? = nil, calendar: Calendar = .current) -> [MessageRow] {
        let days = messages.map { MessageTime.day($0.at, calendar: calendar) }
        let unread = unreadFrom.flatMap { id in messages.firstIndex { $0.id == id } }
        func sameRun(_ a: Int, _ b: Int) -> Bool {
            days[a] == days[b] && b != unread && Self.author(messages[a]) == Self.author(messages[b])
        }
        return messages.indices.map { index in
            let opensDay = index == 0 || days[index] != days[index - 1]
            return MessageRow(
                message: messages[index],
                firstInRun: index == 0 || !sameRun(index - 1, index),
                day: opensDay ? days[index] : nil,
                unreadStart: index == unread
            )
        }
    }

    /// Who a run belongs to: the person for every one of its own devices, else the sending device.
    /// What happened to the room stands alone, so the message after it shows its author again.
    private static func author(_ message: ChatMessage) -> String {
        if message.system != nil { return "system/\(message.id)" }
        return message.own ? "own" : message.senderDeviceId
    }

    /// The members busy right now: agents at work, people typing or recording a voice message.
    static func liveMembers(_ room: RoomInfo, _ activity: [Activity], mine: Set<String>) -> [LiveMember] {
        activity.filter { !mine.contains($0.deviceId) && ($0.presence == .working || $0.typing || $0.recording) }.compactMap { busy in
            room.members.first { $0.deviceId == busy.deviceId }.map { member in
                LiveMember(face: Face(member), working: busy.presence == .working, recording: busy.recording, step: busy.step)
            }
        }
    }

    /// In a direct chat, whether the other person shares that one of its devices is online now;
    /// only presence the person shares counts, and it expires as the core says.
    static func peerOnline(_ room: RoomInfo, _ activity: [Activity], mine: Set<String>) -> Bool {
        guard let peer = room.peer else { return false }
        let devices = Set(room.members.filter { $0.personId == peer && !mine.contains($0.deviceId) }.map(\.deviceId))
        return activity.contains { devices.contains($0.deviceId) && ($0.presence == .online || $0.presence == .working) }
    }

    /// The names under the room title: the other members once each, then you.
    static func memberNames(_ room: RoomInfo, mine: Set<String>, terminal: Bool) -> String {
        var seen = Set<String>()
        let others = room.members.filter { !mine.contains($0.deviceId) && seen.insert($0.personId ?? $0.deviceId).inserted }
        let names = others.map { member in
            terminal ? handle(member.name) + (member.kind == .agent ? " [ai]" : "") : member.name
        }
        if names.isEmpty { return terminal ? String(localized: "only you") : String(localized: "Only you") }
        return (names + [String(localized: "you")]).formatted(.list(type: .and))
    }

    /// One face per person or agent, as the header stacks them.
    static func faces(_ room: RoomInfo) -> [Face] {
        var seen = Set<String>()
        return room.members.filter { seen.insert($0.personId ?? $0.deviceId).inserted }.map(Face.init)
    }

    /// A Terminal handle: the name in lowercase, its words joined.
    static func handle(_ name: String) -> String {
        name.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: "-")
    }

    /// The Terminal prompt, `me@room ›`, with each side kept short enough to leave room for the text.
    static func prompt(me: String, room: String) -> String {
        "\(handle(me).prefix(10))@\(handle(room).prefix(14)) ›"
    }
}

/// A member busy right now: an agent at work, with the step it names when it names one, someone
/// recording a voice message, or someone typing.
struct LiveMember: Identifiable {
    let face: Face
    let working: Bool
    var recording = false
    var step: String?

    var id: String { face.id }
    var name: String { face.name }
    var kind: DeviceKind { face.kind }

    /// The Everyday line: `Claude · Drafting release notes`, or what the member does without a step.
    var status: String {
        if recording { return String(localized: "\(name) is recording a voice message…") }
        guard working else { return String(localized: "\(name) is typing…") }
        guard let step else { return String(localized: "\(name) is working on it") }
        return "\(name) · \(step)"
    }

    /// What VoiceOver reads for the line in both presets.
    var spoken: String {
        guard working, let step else { return status }
        return String(localized: "\(name) is working: \(step)")
    }

    /// The Terminal command after ▶: `drafting release notes…`, `working on it…` or `typing…`.
    var command: String {
        if recording { return String(localized: "recording a voice message…") }
        guard working else { return String(localized: "typing…") }
        guard let step else { return String(localized: "working on it…") }
        let trimmed = step.trimmingCharacters(in: CharacterSet(charactersIn: ".…").union(.whitespaces))
        return trimmed.lowercased() + "…"
    }
}
