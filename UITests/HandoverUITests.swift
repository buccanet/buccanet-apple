import XCTest

/// The only admin's handover and the approval switch, live on a relay, with bucca devices asking to
/// join between the steps. One app runs `testLeaveHandingOver` while the other runs
/// `testTakeOverAndLetIn`; a script reads the REPORT lines in the test logs and starts the bucca
/// joins they call for. An invitation accepted while the relay is out of reach stays: the script
/// runs `testInvitationArrives`, takes the relay away for `testAcceptOffline`, and brings it back
/// for `testAcceptAgain`. Screenshots are attachments of the test results.
@MainActor
final class HandoverUITests: XCTestCase {
    private let environment = ProcessInfo.processInfo.environment

    /// Makes TEST_ROOM with approval on and reports its invite link, lets TEST_SUCCESSOR in, waits
    /// for TEST_WAITING to ask, then leaves naming TEST_SUCCESSOR in the sheet the only admin sees.
    func testLeaveHandingOver() throws {
        let room = try value("TEST_ROOM"), successor = try value("TEST_SUCCESSOR"), waiting = try value("TEST_WAITING")
        let app = launch()
        app.createGroup(room)
        XCTAssertTrue(composer(app).waitForExistence(timeout: 20), "the room did not open")
        report("invite", try inviteLink(app))
        openDetails(app)
        letIn(successor, app)
        report("successor-in", successor)
        XCTAssertTrue(request(from: waiting, app).waitForExistence(timeout: 120), "\(waiting) is not waiting:\n\(app.debugDescription)")
        shot("leaver-waiting", app)
        let leave = area(app).descendants(matching: .any).matching(identifier: "leave-room").firstMatch
        app.reveal(leave)
        app.tap(leave)
        app.choose("confirm-leave", title: "Leave")
        let pick = element(app, "new-admin", containing: successor)
        XCTAssertTrue(pick.waitForExistence(timeout: 20), "no new admin to choose:\n\(app.debugDescription)")
        shot("choose-admin", app)
        app.tap(pick)
        XCTAssertTrue(roomRow(room, app).waitForNonExistence(timeout: 30), "the room stayed after the leave")
        report("left", room)
    }

    /// Joins from the leaver's invite TEST_INVITE, takes the admin role over once the leaver is
    /// gone, lets in the TEST_WAITING names, turns approval off for TEST_OPEN_JOIN to come in at
    /// once, then on again for TEST_LAST_JOIN to wait.
    func testTakeOverAndLetIn() throws {
        let room = try value("TEST_ROOM"), leaver = try value("TEST_LEAVER")
        let waiting = try value("TEST_WAITING").split(separator: ",").map(String.init)
        let app = launch()
        app.openSheet(menuItem: "Join Room", button: "join")
        let field = app.textFields["invite-link"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        app.paste(try value("TEST_INVITE"), into: field)
        app.tap(app.buttons["Ask to join"])
        // The request waits under the room's name until the leaver lets this device in.
        let row = roomRow(room, app)
        XCTAssertTrue(row.waitForExistence(timeout: 400), "the leaver did not let this device in")
        app.tap(row)
        XCTAssertTrue(app.showing("\(leaver) left").waitForExistence(timeout: 240), "the leaver did not leave")
        openDetails(app)
        for name in waiting {
            XCTAssertTrue(request(from: name, app).waitForExistence(timeout: 120), "\(name) is not waiting for the successor:\n\(app.debugDescription)")
        }
        shot("successor-waiting", app)
        waiting.forEach { letIn($0, app) }
        shot("successor-let-in", app)
        try switchApproval(on: false, app)
        let open = try value("TEST_OPEN_JOIN")
        XCTAssertTrue(app.showing("\(open) joined").waitForExistence(timeout: 120), "\(open) did not come in at once:\n\(app.debugDescription)")
        shot("approval-off-joined", app)
        try switchApproval(on: true, app)
        let last = try value("TEST_LAST_JOIN")
        XCTAssertTrue(request(from: last, app).waitForExistence(timeout: 120), "\(last) did not wait with approval on")
        shot("approval-on-waiting", app)
    }

    /// Waits for TEST_FROM's invitation while the relay is reachable, so the core holds it.
    func testInvitationArrives() throws {
        let app = launch()
        XCTAssertTrue(invitation(try value("TEST_FROM"), app).waitForExistence(timeout: 120), "the invitation did not show:\n\(app.debugDescription)")
        report("invitation-shown", "yes")
    }

    /// With the relay out of reach, Accept fails with the network sentence and the invitation stays.
    func testAcceptOffline() throws {
        let app = launch()
        let invitation = invitation(try value("TEST_FROM"), app)
        XCTAssertTrue(invitation.waitForExistence(timeout: 30), "the invitation is gone before the accept")
        app.tap(invitation.buttons["accept-invitation"])
        XCTAssertTrue(text(app, containing: "can't reach the relay").waitForExistence(timeout: 60), "the offline accept said nothing:\n\(app.debugDescription)")
        XCTAssertTrue(invitation.exists, "the invitation went with the failed accept")
        shot("offline-accept", app)
    }

    /// Once the relay is back, the invitation the offline accept kept is accepted.
    func testAcceptAgain() throws {
        let app = launch()
        let invitation = invitation(try value("TEST_FROM"), app)
        XCTAssertTrue(invitation.waitForExistence(timeout: 30), "the invitation did not stay after the offline accept")
        shot("kept-invitation", app)
        app.tap(invitation.buttons["accept-invitation"])
        XCTAssertTrue(invitation.waitForNonExistence(timeout: 60), "the second accept did not go through:\n\(app.debugDescription)")
        shot("online-accept", app)
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication.buccanet()
        app.launch()
        app.onboard(as: environment["TEST_NAME"] ?? "Handover")
        return app
    }

    /// Opens Invite with a link from the room's menu and reads the link it shows.
    private func inviteLink(_ app: XCUIApplication) throws -> String {
        app.tap(app.descendants(matching: .any).matching(identifier: "conversation-more").firstMatch)
        app.choose("invite-link", title: "Invite with a link")
        let link = app.descendants(matching: .any).matching(identifier: "invite-link-text").firstMatch
        XCTAssertTrue(link.waitForExistence(timeout: 30), "no invite link:\n\(app.debugDescription)")
        let text = link.shownText
        app.tap(app.buttons["Done"].firstMatch)
        return text
    }

    /// Turns Approve new members in Room settings and waits for the line the room shows.
    private func switchApproval(on: Bool, _ app: XCUIApplication) throws {
        let settings = area(app).descendants(matching: .any).matching(identifier: "room-settings").firstMatch
        app.reveal(settings)
        app.tap(settings)
        let toggle = area(app).descendants(matching: .any).matching(identifier: "setting-approval")
            .matching(NSPredicate(format: "elementType == %d OR elementType == %d", XCUIElement.ElementType.switch.rawValue, XCUIElement.ElementType.checkBox.rawValue))
            .firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 10), "no approval switch:\n\(app.debugDescription)")
        XCTAssertTrue(toggle.isEnabled, "the successor cannot change approval")
        #if os(iOS)
        toggle.switches.firstMatch.exists ? toggle.switches.firstMatch.tap() : toggle.tap()
        #else
        app.tap(toggle)
        #endif
        let state = on ? "1" : "0"
        XCTAssertTrue(toggle.wait(for: \.stringValue, toEqual: state, timeout: 20), "approval did not turn \(on ? "on" : "off")")
        shot(on ? "approval-on" : "approval-off", app)
        report(on ? "approval-on" : "approval-off", on ? "on" : "off")
        backToDetails(app)
    }

    private func openDetails(_ app: XCUIApplication) {
        let people = app.buttons["people"].firstMatch
        XCTAssertTrue(people.waitForExistence(timeout: 20), "no People button")
        app.tap(people)
    }

    private func backToDetails(_ app: XCUIApplication) {
        #if os(iOS)
        app.tap(app.navigationBars.buttons.element(boundBy: 0))
        #else
        let back = app.sheets.firstMatch.buttons.matching(NSPredicate(format: "label == 'Back' OR identifier == 'BackButton'")).firstMatch
        app.tap(back.exists ? back : app.sheets.firstMatch.buttons.element(boundBy: 0))
        #endif
    }

    /// Lets `name` in from Waiting to join and waits for them among the members. The other app
    /// may still be starting its simulator, so the request has minutes to arrive.
    private func letIn(_ name: String, _ app: XCUIApplication) {
        let row = request(from: name, app)
        XCTAssertTrue(row.waitForExistence(timeout: 400), "\(name) is not waiting:\n\(app.debugDescription)")
        app.reveal(row)
        app.tap(row.buttons["let-in"])
        XCTAssertTrue(member(name, app).waitForExistence(timeout: 120), "\(name) was not let in:\n\(app.debugDescription)")
    }

    /// A room's row in the list, which a request waiting under the room's name is not.
    private func roomRow(_ name: String, _ app: XCUIApplication) -> XCUIElement {
        #if os(macOS)
        app.outlines.firstMatch.cells.containing(NSPredicate(format: "identifier == 'room-preview' AND (label CONTAINS %@ OR value CONTAINS %@)", name, name)).firstMatch
        #else
        app.cells.containing(NSPredicate(format: "label CONTAINS %@", name)).containing(.any, identifier: "room-preview").firstMatch
        #endif
    }

    private func invitation(_ from: String, _ app: XCUIApplication) -> XCUIElement {
        element(app, "invitation", containing: from)
    }

    private func request(from name: String, _ app: XCUIApplication) -> XCUIElement {
        element(app, "join-request", containing: name)
    }

    private func member(_ name: String, _ app: XCUIApplication) -> XCUIElement {
        area(app).descendants(matching: .any).matching(NSPredicate(format: "label == %@ OR value == %@", name, name)).firstMatch
    }

    private func composer(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "composer").firstMatch
    }

    /// Where a room's details show: the Mac's sheet, whose requests repeat the ones in the
    /// sidebar and the conversation behind it, or the iPhone's screen.
    private func area(_ app: XCUIApplication) -> XCUIElement {
        #if os(macOS)
        app.sheets.firstMatch.exists ? app.sheets.firstMatch : app
        #else
        app
        #endif
    }

    private func element(_ app: XCUIApplication, _ identifier: String, containing text: String) -> XCUIElement {
        area(app).descendants(matching: .any).matching(identifier: identifier)
            .containing(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", text, text)).firstMatch
    }

    private func text(_ app: XCUIApplication, containing text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", text, text)).firstMatch
    }

    private func value(_ key: String) throws -> String {
        try XCTUnwrap(environment[key], "\(key) is required")
    }

    /// A line the script waits for in the test log.
    private func report(_ key: String, _ value: String) {
        print("REPORT \(key) \(value)")
    }

    /// Keeps what the app shows now among the test's results.
    private func shot(_ name: String, _ app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

private extension XCUIElement {
    /// A switch's value as text: "1" when on, on the iPhone and the Mac alike.
    var stringValue: String {
        switch value {
        case let number as NSNumber: number.stringValue
        case let text as String: text
        default: ""
        }
    }
}
