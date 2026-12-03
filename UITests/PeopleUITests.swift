import XCTest

/// Phase 3 flows on the iPhone, each played against bucca profiles by `.tmp/p3/run.sh`. Values
/// come in through xcodebuild's TEST_RUNNER_ prefix. What the app hands out (its contact link,
/// a device link, a code) goes to the files of TEST_OUT, which the script reads while the test runs.
@MainActor
final class PeopleUITests: XCTestCase {
    private var environment: [String: String] { ProcessInfo.processInfo.environment }

    /// Onboards when needed, opens Contacts and hands out this person's contact link.
    func testPublishContactLink() throws {
        let app = launch()
        open(app, sheet: "contacts")
        app.tap(app.buttons["copy-contact-link"])
        let link = app.staticTexts["my-contact-link"]
        XCTAssertTrue(link.waitForExistence(timeout: 30))
        report("contact-link", link.shownText)
    }

    /// Adds TEST_CONTACT from its link, messages TEST_PEER in a direct chat, and reads the answer.
    func testContactAndDirect() throws {
        let contact = try value("TEST_CONTACT"), peer = try value("TEST_PEER"), answer = try value("TEST_ANSWER")
        let app = launch()
        open(app, sheet: "contacts")
        app.type(contact, into: app.textFields["contact-link-field"])
        app.tap(app.buttons["add-contact"])
        let row = element(app, "contact", containing: peer)
        XCTAssertTrue(row.waitForExistence(timeout: 20), "the contact did not show")
        app.tap(row.buttons["message-contact"])
        say("Hello \(peer) from the iPhone, in our direct chat", in: app)
        XCTAssertTrue(text(app, containing: answer).waitForExistence(timeout: 90), "no answer in the direct chat")
    }

    /// Accepts the invitation from TEST_FROM, who is no contact, and answers in the room it opens.
    func testAcceptInvitation() throws {
        let from = try value("TEST_FROM"), answer = try value("TEST_ANSWER")
        let app = launch()
        let invitation = element(app, "invitation", containing: from)
        XCTAssertTrue(invitation.waitForExistence(timeout: 90), "the invitation did not show:\n\(app.debugDescription)")
        app.tap(invitation.buttons["accept-invitation"])
        // The room's row names the inviter; the invitation and the note that confirms the answer name them too.
        let room = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@ AND NOT (label CONTAINS 'invites') AND identifier != 'notice'", from)).firstMatch
        XCTAssertTrue(room.waitForExistence(timeout: 60), "the room did not open:\n\(app.debugDescription)")
        app.tap(room)
        say("The iPhone accepted your invitation", in: app)
        XCTAssertTrue(text(app, containing: answer).waitForExistence(timeout: 90), "no answer in the room")
    }

    /// Hands out a device link, shows the code of the device that opened it, lets it in once the
    /// script confirms the code, and lists TEST_DEVICE among this person's devices.
    func testLinkDevice() throws {
        let device = try value("TEST_DEVICE")
        let app = launch()
        open(app, sheet: "devices")
        app.tap(app.buttons["link-device"])
        let link = app.staticTexts["device-link"]
        XCTAssertTrue(link.waitForExistence(timeout: 30))
        report("device-link", link.shownText)
        let code = app.staticTexts["waiting-code"]
        XCTAssertTrue(code.waitForExistence(timeout: 120), "no device asked to join:\n\(app.debugDescription)")
        report("waiting-code", code.shownText)
        app.tap(app.buttons["let-in-device"])
        XCTAssertTrue(element(app, "device", containing: device).waitForExistence(timeout: 90), "the device is not listed:\n\(app.debugDescription)")
    }

    /// On a fresh device: joins the person of TEST_LINK, shows the code, and once let in holds
    /// that person's contact TEST_CONTACT.
    func testJoinAsDevice() throws {
        let link = try value("TEST_LINK"), contact = try value("TEST_CONTACT")
        let app = launch()
        open(app, sheet: "devices")
        app.tap(app.buttons["join-as-device"])
        app.type(link, into: app.textFields["device-link-field"])
        app.tap(app.buttons["ask-join-device"])
        let code = app.staticTexts["device-code"]
        XCTAssertTrue(code.waitForExistence(timeout: 30))
        report("device-code", code.shownText)
        XCTAssertTrue(app.staticTexts["device-joined"].waitForExistence(timeout: 120), "the other device did not let this one in:\n\(app.debugDescription)")
        app.tap(app.buttons["device-done"])
        open(app, sheet: "contacts")
        XCTAssertTrue(element(app, "contact", containing: contact).waitForExistence(timeout: 30), "the person's contact did not arrive:\n\(app.debugDescription)")
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication.buccanet()
        app.launch()
        app.onboard(as: environment["TEST_NAME"] ?? "Iphone")
        return app
    }

    /// The Mac opens Contacts and Devices from the File menu, as people do once the toolbar folds
    /// them away; the iPhone opens them from the room list's toolbar.
    private func open(_ app: XCUIApplication, sheet button: String) {
        app.openSheet(menuItem: button == "contacts" ? "Contacts" : "Devices", button: button)
    }

    private func say(_ line: String, in app: XCUIApplication) {
        let composer = app.descendants(matching: .any).matching(identifier: "composer").firstMatch
        XCTAssertTrue(composer.waitForExistence(timeout: 30), "the conversation did not open")
        app.type(line, into: composer)
        app.send()
        XCTAssertTrue(app.staticTexts[line].waitForExistence(timeout: 15))
    }

    private func element(_ app: XCUIApplication, _ identifier: String, containing text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier)
            .containing(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func text(_ app: XCUIApplication, containing text: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func value(_ key: String) throws -> String {
        try XCTUnwrap(environment[key], "\(key) is required")
    }

    /// Prints the value for the log and writes it where the script waits for it.
    private func report(_ key: String, _ value: String) {
        print("REPORT \(key) \(value)")
        guard let out = environment["TEST_OUT"] else { return }
        try? value.write(toFile: "\(out)/\(key).txt", atomically: true, encoding: .utf8)
    }
}
