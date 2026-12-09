import Foundation

/// What a failure tells the person. The core's `reason` is written for developers, so the app
/// words every failure from the stable code the core passes next to it.
enum ErrorWording {
    static let network = "Buccanet can't reach the relay right now. It keeps trying and catches up when you're back online."
    static let relayUnavailable = "The relay isn't answering right now. Try again in a moment."
    static let roomFull = "This room is full."
    static let alreadyMember = "You're already in this room."
    static let handleUnknown = "The relay holds no card under this name. A name works once and lasts 10 minutes, so ask your friend for a new one."
    static let rateLimited = "This device made too many tries. Try again later."
    static let other = "That didn't work. Try again."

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
        default: other
        }
    }
}
