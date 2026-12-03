import Foundation

/// One message as the conversation lays it out. A run is the messages one sender wrote in a row on
/// one day; `day` is set on the message that opens a day.
struct MessageRow: Identifiable {
    let message: ChatMessage
    let firstInRun: Bool
    let lastInRun: Bool
    let day: Date?

    var id: UInt64 { message.seq }
}

enum ConversationModel {
    static func rows(_ messages: [ChatMessage], calendar: Calendar = .current) -> [MessageRow] {
        let days = messages.map { MessageTime.day($0.at, calendar: calendar) }
        func sameRun(_ a: Int, _ b: Int) -> Bool {
            days[a] == days[b] && messages[a].senderDeviceId == messages[b].senderDeviceId
        }
        return messages.indices.map { index in
            let opensDay = index == 0 || days[index] != days[index - 1]
            return MessageRow(
                message: messages[index],
                firstInRun: index == 0 || !sameRun(index - 1, index),
                lastInRun: index == messages.count - 1 || !sameRun(index, index + 1),
                day: opensDay ? days[index] : nil
            )
        }
    }

    /// The furthest message someone else read; my texts up to it show as read.
    static func readByOthers(_ activity: [Activity], mine: Set<String>) -> UInt64 {
        activity.filter { !mine.contains($0.deviceId) }.compactMap(\.readSeq).max() ?? 0
    }

    /// The members busy right now: agents at work, people typing.
    static func liveMembers(_ room: RoomInfo, _ activity: [Activity], mine: Set<String>) -> [LiveMember] {
        activity.filter { !mine.contains($0.deviceId) && ($0.presence == .working || $0.typing) }.compactMap { busy in
            room.members.first { $0.deviceId == busy.deviceId }.map { member in
                LiveMember(face: Face(member), working: busy.presence == .working)
            }
        }
    }

    /// The names under the room title: the other members once each, then you.
    static func memberNames(_ room: RoomInfo, mine: Set<String>, terminal: Bool) -> String {
        var seen = Set<String>()
        let others = room.members.filter { !mine.contains($0.deviceId) && seen.insert($0.personId ?? $0.deviceId).inserted }
        let names = others.map { member in
            terminal ? handle(member.name) + (member.kind == .agent ? " [ai]" : "") : member.name
        }
        if names.isEmpty { return terminal ? "only you" : "Only you" }
        return (names + ["you"]).joined(separator: ", ")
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

/// A member busy right now: an agent at work, or someone typing.
struct LiveMember: Identifiable {
    let face: Face
    let working: Bool

    var id: String { face.id }
    var name: String { face.name }
    var kind: DeviceKind { face.kind }

    var status: String { working ? "\(name) is working on it" : "\(name) is typing" }
}

/// A text on its way to the relay, shown at the end of the conversation until the relay takes it.
struct Outgoing: Identifiable {
    let id = UUID()
    let text: String
}
