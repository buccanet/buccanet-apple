import LocalAuthentication
import XCTest
@testable import BuccanetMac

/// The app's side of locked rooms, with the system's check stubbed: Touch ID and the password
/// prompt belong to the system, so a UI test cannot answer them, and these tests answer for it.
@MainActor
final class RoomLocksTests: XCTestCase {
    private var room: RoomInfo {
        var room = RoomInfo.fixture()
        room.locked = true
        return room
    }

    func testASuccessfulCheckOpensTheRoomUntilTheAppLeavesTheFront() async {
        let locks = RoomLocks(checker: StubCheck([.opened]))
        XCTAssertFalse(locks.isOpen(room))
        let outcome = await locks.unlock(room)
        XCTAssertEqual(outcome, .opened)
        XCTAssertTrue(locks.isOpen(room))
        locks.lockAll()
        XCTAssertFalse(locks.isOpen(room), "going to the background closes it again")
    }

    func testAFailedCheckKeepsTheRoomClosedAndSaysSo() async {
        let locks = RoomLocks(checker: StubCheck([.failed]))
        let outcome = await locks.unlock(room)
        XCTAssertFalse(locks.isOpen(room))
        XCTAssertEqual(LockWording.line(outcome), "Not recognised. Try again.")
    }

    func testACancelledCheckKeepsTheRoomClosedWithoutAWord() async {
        let locks = RoomLocks(checker: StubCheck([.cancelled]))
        let outcome = await locks.unlock(room)
        XCTAssertFalse(locks.isOpen(room))
        XCTAssertNil(LockWording.line(outcome))
    }

    /// After a lockout the person reads that Unlock asks for the passcode, and the next check,
    /// the passcode, opens the room.
    func testALockoutFallsBackToThePasscode() async {
        let locks = RoomLocks(checker: StubCheck([.lockedOut, .opened]))
        let first = await locks.unlock(room)
        XCTAssertEqual(first, .lockedOut)
        XCTAssertEqual(LockWording.line(first), "Too many tries. Unlock now asks for the device passcode.")
        let second = await locks.unlock(room)
        XCTAssertEqual(second, .opened)
        XCTAssertTrue(locks.isOpen(room))
    }

    func testTheSystemsRefusalsMapToWhatTheRoomShows() {
        XCTAssertEqual(SystemPersonCheck.outcome(of: .userCancel), .cancelled)
        XCTAssertEqual(SystemPersonCheck.outcome(of: .authenticationFailed), .failed)
        XCTAssertEqual(SystemPersonCheck.outcome(of: .biometryLockout), .lockedOut)
        XCTAssertEqual(SystemPersonCheck.outcome(of: .passcodeNotSet), .unavailable)
    }

    func testLockingNeedsADeviceThatCanCheckAndTakingTheLockOffNeedsTheCheck() async {
        let session = Session()
        var open = RoomInfo.fixture()
        open.locked = false
        await RoomLocks(checker: StubCheck([], available: false)).toggle(open, in: session)
        XCTAssertEqual(session.notice, "Set a passcode on this device to lock rooms.")
        await RoomLocks(checker: StubCheck([.failed])).toggle(room, in: session)
        XCTAssertEqual(session.notice, "Not recognised. Try again.", "a failed check leaves the lock on and says why")
    }
}

/// Answers the checks in turn, as the system would.
private final class StubCheck: PersonCheck, @unchecked Sendable {
    private var answers: [RoomLocks.Outcome]
    let available: Bool

    init(_ answers: [RoomLocks.Outcome], available: Bool = true) {
        self.answers = answers
        self.available = available
    }

    func check(reason: String) async -> RoomLocks.Outcome {
        answers.isEmpty ? .cancelled : answers.removeFirst()
    }
}
