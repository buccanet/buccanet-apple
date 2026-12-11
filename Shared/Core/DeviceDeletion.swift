import Foundation

/// What deleting this device does, as the core does it, for the confirmation.
enum DeviceDeletion {
    static func explanation(otherDevices: Int) -> String {
        let person = switch otherDevices {
        case 0: String(localized: "It is your only device, so your contacts, your mailbox and your friend names go with it.")
        case 1: String(localized: "Your other device keeps working and holds your contacts.")
        default: String(localized: "Your \(otherDevices) other devices keep working and hold your contacts.")
        }
        return String(localized: "This device leaves every room. The relay deletes what it holds for it. The keys and messages on this device are erased. \(person) This cannot be undone.")
    }
}
