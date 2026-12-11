import Foundation

/// What the person reads when the relay refused a change to a message. The core names the change;
/// its reason is written for developers and goes to the log.
enum ChangeWording {
    static func refused(_ change: String) -> String {
        switch change {
        case "edit": String(localized: "Your edit wasn't saved. Your text is back in the composer.")
        case "deletion": String(localized: "This message couldn't be deleted for everyone.")
        case "reaction": String(localized: "Your reaction wasn't saved.")
        case "pin": String(localized: "This message couldn't be pinned.")
        case "vote": String(localized: "Your vote wasn't saved.")
        case "poll close": String(localized: "This poll couldn't be closed.")
        case "answer": String(localized: "Your answer wasn't saved.")
        case "event change": String(localized: "Your change to this event wasn't saved.")
        default: ErrorWording.other
        }
    }
}
