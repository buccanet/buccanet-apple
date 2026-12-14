import LocalAuthentication
import Observation

/// Which locked rooms the person opened since the app last went to the background. A locked room
/// opens only after the system's own check: Face ID or Touch ID, else the device passcode or the
/// Mac's password. Going to the background closes every one again.
@MainActor
@Observable
final class RoomLocks {
    private(set) var unlocked: Set<String> = []
    @ObservationIgnored private let checker: PersonCheck

    enum Outcome: Equatable {
        case opened
        case cancelled
        /// The face, finger or code did not match.
        case failed
        /// Too many failed tries: the system now asks for the device passcode or the password.
        case lockedOut
        /// The device has no passcode, so nothing can stand in front of the room.
        case unavailable
    }

    init(checker: PersonCheck = SystemPersonCheck()) {
        self.checker = checker
    }

    func isOpen(_ room: RoomInfo) -> Bool {
        !room.locked || unlocked.contains(room.roomId)
    }

    /// Asks the system to check the person, then opens the room for this visit.
    func unlock(_ room: RoomInfo) async -> Outcome {
        let outcome = await checker.check(reason: String(localized: "Unlock this room"))
        if outcome == .opened { unlocked.insert(room.roomId) }
        return outcome
    }

    /// Locks a room, or takes its lock off after the system checks the person. Locking needs a
    /// device that can check the person.
    func toggle(_ room: RoomInfo, in session: Session) async {
        if room.locked {
            let outcome = await checker.check(reason: ChatWording.removeLock(room))
            guard outcome == .opened else {
                if let line = LockWording.line(outcome) { session.notice = line }
                return
            }
            await session.setLocked(room, false)
        } else if checker.available {
            await session.setLocked(room, true)
        } else {
            session.notice = String(localized: "Set a passcode on this device to lock rooms.")
        }
    }

    func lockAll() {
        unlocked = []
    }
}

/// The system's check of the person, kept behind a protocol so the lock flow runs in tests.
protocol PersonCheck: Sendable {
    /// True when the device can check the person, which locking a room needs.
    var available: Bool { get }
    func check(reason: String) async -> RoomLocks.Outcome
}

/// Face ID or Touch ID, falling back to the device passcode or the Mac's password.
struct SystemPersonCheck: PersonCheck {
    var available: Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    }

    func check(reason: String) async -> RoomLocks.Outcome {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else { return .unavailable }
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) ? .opened : .failed
        } catch let error as LAError {
            return Self.outcome(of: error.code)
        } catch {
            return .failed
        }
    }

    /// What a refusal of the system's check means for the room.
    static func outcome(of code: LAError.Code) -> RoomLocks.Outcome {
        switch code {
        case .userCancel, .systemCancel, .appCancel, .userFallback: .cancelled
        case .biometryLockout: .lockedOut
        case .passcodeNotSet, .biometryNotAvailable, .biometryNotEnrolled: .unavailable
        default: .failed
        }
    }
}

/// What the person reads after a check that did not open the room; nothing after a cancel.
enum LockWording {
    static func line(_ outcome: RoomLocks.Outcome) -> String? {
        switch outcome {
        case .opened, .cancelled: nil
        case .failed: String(localized: "Not recognised. Try again.")
        case .lockedOut: String(localized: "Too many tries. Unlock now asks for the device passcode.")
        case .unavailable: String(localized: "Set a passcode on this device to open locked rooms.")
        }
    }
}
