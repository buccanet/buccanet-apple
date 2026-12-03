import Foundation

/// What a failure tells the person. The core's `reason` is written for developers, so the app
/// words every failure from the stable code the core passes next to it.
enum ErrorWording {
    static let network = "Buccanet can't reach the relay right now. It keeps trying and catches up when you're back online."
    static let relayUnavailable = "The relay isn't answering right now. Try again in a moment."
    static let roomFull = "This room is full."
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
        default: other
        }
    }
}
