@testable import BuccanetMac

/// Records as the core hands them over, with every field a test leaves out at its plain value.
extension ChatMessage {
    static func fixture(
        _ seq: UInt64, id: String? = nil, room: String = "r", from device: String = "eve-phone", author: String = "Eve Adams",
        text: String = "hi", at: String = "2026-12-06T10:00:00.000Z", own: Bool = false, delivery: Delivery? = nil,
        unreadable: Bool = false, system: SystemEvent? = nil
    ) -> ChatMessage {
        ChatMessage(
            roomId: room, id: id ?? "m\(seq)", seq: seq, senderDeviceId: device, authorName: author, authorKind: .human,
            text: text, at: at, own: own, shared: false, mentions: [], unreadable: unreadable, delivery: delivery, failure: nil,
            replyTo: nil, forwarded: false, editedAt: nil, deleted: false, reactions: [], pinned: false, starred: false,
            attachments: [], mentionsAll: false, poll: nil, event: nil, system: system, expiresAtMs: nil, linkPreview: nil, largeEmoji: 0, contact: nil, unsupported: false
        )
    }
}

extension RoomInfo {
    static func fixture(
        members: [MemberInfo] = [], peer: String? = nil, last: ChatMessage? = nil, draft: String? = nil
    ) -> RoomInfo {
        RoomInfo(
            roomId: "r", title: "Crew", policy: defaultRoomPolicy(), members: members, admin: true, lastSeq: 9,
            rules: nil, rulesVersion: 0, readSeq: 0, unread: 0, peer: peer, devices: false, notifications: .every, notificationsChosen: false, stranger: false, peerName: nil, peerLeft: false,
            lastActivityMs: 0, lastMessage: last, draft: draft, draftReply: nil, pinned: [], pinnedAtMs: nil, archived: false,
            markedUnread: false, locked: false, lists: [], description: nil, photo: nil, adminsOnly: false,
            disappearingSecs: 0, shareHistory: true, mayWrite: true, unreadMentions: 0, firstUnreadMention: nil
        )
    }
}

extension MemberInfo {
    static func fixture(_ deviceId: String, name: String, personId: String?, admin: Bool = false) -> MemberInfo {
        MemberInfo(
            deviceId: deviceId, name: name, kind: .human, admin: admin, personId: personId, photo: nil, silenced: false,
            own: false, verified: false, invitable: true
        )
    }
}
