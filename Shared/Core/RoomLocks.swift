import LocalAuthentication
import Observation

/// Which locked rooms the person opened since the app last went to the background. A locked room
/// opens only after the system's own check: Face ID or Touch ID, else the device passcode or the
/// Mac's password. Going to the background closes every one again.
@MainActor
@Observable
final class RoomLocks {
    private(set) var unlocked: Set<String> = []

    enum Outcome: Equatable {
        case opened
        case cancelled
        /// The device has no passcode, so nothing can stand in front of the room.
        case unavailable
    }

    func isOpen(_ room: RoomInfo) -> Bool {
        !room.locked || unlocked.contains(room.roomId)
    }

    /// Asks the system to check the person, then opens the room for this visit.
    func unlock(_ room: RoomInfo) async -> Outcome {
        let outcome = await Self.check(String(localized: "Unlock this room"))
        if outcome == .opened { unlocked.insert(room.roomId) }
        return outcome
    }

    /// Locks a room, or takes its lock off after the system checks the person. Locking needs a
    /// device that can check the person.
    static func toggle(_ room: RoomInfo, in session: Session) async {
        if room.locked {
            guard await check(ChatWording.removeLock(room)) == .opened else { return }
            await session.setLocked(room, false)
        } else if available {
            await session.setLocked(room, true)
        } else {
            session.notice = String(localized: "Set a passcode on this device to lock rooms.")
        }
    }

    /// Asks the system to check the person before a lock is taken off.
    static func check(_ reason: String) async -> Outcome {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else { return .unavailable }
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) ? .opened : .cancelled
        } catch {
            return .cancelled
        }
    }

    /// True when the device can check the person, which locking a room needs.
    static var available: Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    }

    func lockAll() {
        unlocked = []
    }
}
