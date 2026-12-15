import Foundation

/// What a failure tells the person. The core's `reason` is written for developers, so the app
/// words every failure from the stable code the core passes next to it.
enum ErrorWording {
    static var network: String { String(localized: "Buccanet can't reach the relay right now. It keeps trying and catches up when you're back online.") }
    static var relayUnavailable: String { String(localized: "The relay isn't answering right now. Try again in a moment.") }
    static var roomFull: String { String(localized: "This room is full.") }
    static var alreadyMember: String { String(localized: "You're already in this room.") }
    static var handleUnknown: String { String(localized: "The relay holds no card under this name. A name works once and lasts 10 minutes, so ask your friend for a new one.") }
    static var rateLimited: String { String(localized: "This device made too many tries. Try again later.") }
    static var attachmentTooLarge: String { String(localized: "This attachment is over \(AttachmentLimit.size), the most an attachment can hold.") }
    static var inviteExpired: String { String(localized: "This invite link expired or was revoked. Ask an admin of the room for a new one.") }
    static var adminPending: String { String(localized: "Your admin role is being set up. Try again in a moment.") }
    static var other: String { String(localized: "That didn't work. Try again.") }

    /// The core refused a leave: the person is the room's last admin and others remain.
    static func lastAdmin(_ error: Error) -> Bool {
        guard case let BuccanetError.Failed(_, code) = error else { return false }
        return code == "last_admin"
    }

    /// The core refused a handover: this device holds no card of the member named to take the
    /// admin role over yet, so the person picks another.
    static func successorNotReady(_ error: Error) -> Bool {
        guard case let BuccanetError.Failed(_, code) = error else { return false }
        return code == "successor_not_ready"
    }

    static func message(for error: Error) -> String {
        guard case let BuccanetError.Failed(_, code) = error else { return other }
        return message(code: code)
    }

    static func message(code: String?) -> String {
        switch code {
        case "network": network
        case "relay_unavailable": relayUnavailable
        case "room_full": roomFull
        case "already_member": alreadyMember
        case "handle_unknown": handleUnknown
        case "rate_limited": rateLimited
        case "admin_pending": adminPending
        case "invite_expired": inviteExpired
        case "attachment_too_large": attachmentTooLarge
        default: other
        }
    }
}
