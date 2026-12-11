import XCTest
@testable import BuccanetMac

/// The rules behind Report and Delete this device, without the relay.
@MainActor
final class ReportingTests: XCTestCase {
    private let eve = MemberInfo(deviceId: "eve-phone", name: "Eve", kind: .human, admin: false, personId: "eve", photo: nil, silenced: false, own: false)
    private let stranger = MemberInfo(deviceId: "x-phone", name: "X", kind: .human, admin: false, personId: nil, photo: nil, silenced: false, own: false)

    private func room(_ members: [MemberInfo]) -> RoomInfo {
        RoomInfo(
            roomId: "r", title: "Crew", policy: defaultRoomPolicy(), members: members, admin: true, lastSeq: 9,
            rules: nil, rulesVersion: 0, readSeq: 0, unread: 0, peer: nil, devices: false, notifications: .every,
            lastActivityMs: 0, lastMessage: nil, draft: nil
        )
    }

    private func message(_ seq: UInt64, from device: String, own: Bool = false, unreadable: Bool = false) -> ChatMessage {
        ChatMessage(
            roomId: "r", id: "m\(seq)", seq: seq, senderDeviceId: device, authorName: "Eve", authorKind: .human, text: "hi",
            at: "2026-12-06T10:00:00.000Z", own: own, shared: false, mentions: [], unreadable: unreadable,
            delivery: own ? .sent : nil, failure: nil
        )
    }

    func testReasonsKeepTheirOrder() {
        XCTAssertEqual(Reporting.reasons.map(\.reason), [.spam, .harassment, .sexualContent, .violence, .illegalContent, .other])
    }

    func testAMessageNamesItsAuthorAndSeq() throws {
        let target = try XCTUnwrap(Reporting.target(message(7, from: "eve-phone"), in: room([eve])))
        XCTAssertEqual(target.subject, "eve")
        XCTAssertEqual(target.personId, "eve")
        let report = Reporting.report(target, reason: .harassment, details: "  rude \n")
        XCTAssertEqual(report.roomId, "r")
        XCTAssertEqual(report.messageSeqs, [7])
        XCTAssertEqual(report.details, "rude")
    }

    /// Mine, unreadable, or from a device that left the room: the core quotes none of them.
    func testSomeMessagesCannotBeReported() {
        let crew = room([eve])
        XCTAssertNil(Reporting.target(message(1, from: "eve-phone", own: true), in: crew))
        XCTAssertNil(Reporting.target(message(2, from: "eve-phone", unreadable: true), in: crew))
        XCTAssertNil(Reporting.target(message(3, from: "gone-phone"), in: crew))
    }

    func testAMemberWithoutPersonIsReportedByDeviceAndCannotBeBlocked() {
        let target = Reporting.target(stranger, in: room([stranger]))
        XCTAssertEqual(target.subject, "x-phone")
        XCTAssertNil(target.personId)
    }

    func testDetailsAreTrimmedCappedAndLeftOutWhenEmpty() {
        let contact = Contact(personId: "p1", name: "Ivy", kind: .human, devices: ["d1"], blocked: false, photo: nil)
        let target = Reporting.target(contact)
        XCTAssertNil(Reporting.report(target, reason: .spam, details: "  \n ").details)
        XCTAssertEqual(Reporting.report(target, reason: .spam, details: String(repeating: "a", count: 2500)).details?.count, 2000)
        XCTAssertNil(Reporting.report(target, reason: .spam, details: "").roomId)
    }

    func testTheNoticeNamesTheBlockAndTheReview() {
        XCTAssertEqual(Reporting.sentNotice(name: "Eve", blocked: false), "Report sent. The Buccanet maintainers review it within 24 hours.")
        XCTAssertEqual(
            Reporting.sentNotice(name: "Eve", blocked: true),
            "Report sent. Eve is blocked. The Buccanet maintainers review it within 24 hours."
        )
    }

    func testDeletionSaysWhatTheOtherDevicesKeep() {
        XCTAssertTrue(DeviceDeletion.explanation(otherDevices: 0).contains("only device"))
        XCTAssertTrue(DeviceDeletion.explanation(otherDevices: 1).contains("Your other device keeps working"))
        XCTAssertTrue(DeviceDeletion.explanation(otherDevices: 2).contains("Your 2 other devices keep working"))
    }
}
