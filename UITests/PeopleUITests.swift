import XCTest

/// People flows on the iPhone and the Mac, each played against bucca profiles by `.tmp/p3/run.sh`. Values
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

    /// Adds TEST_CONTACT from its link in Add a friend, messages TEST_PEER in a direct chat, and reads the answer.
    func testContactAndDirect() throws {
        let contact = try value("TEST_CONTACT"), peer = try value("TEST_PEER"), answer = try value("TEST_ANSWER")
        let app = launch()
        let added = addByLink(contact, peer: peer, in: app)
        app.tap(added.buttons["message-friend"])
        say("Hello \(peer) from the iPhone, in our direct chat", in: app)
        XCTAssertTrue(text(app, containing: answer).waitForExistence(timeout: 90), "no answer in the direct chat")
    }

    /// Shares a friend name for the script to claim with a bucca profile, then adds TEST_PEER by the
    /// name TEST_FRIEND_NAME that its profile shared, and opens the direct chat with Message.
    func testAddFriendByName() throws {
        let name = try value("TEST_FRIEND_NAME"), peer = try value("TEST_PEER")
        let app = launch()
        open(app, sheet: "contacts")
        app.tap(app.buttons["add-friend"])
        app.tap(app.buttons["create-friend-name"])
        let shared = app.staticTexts["friend-name"]
        XCTAssertTrue(shared.waitForExistence(timeout: 30), "no friend name:\n\(app.debugDescription)")
        XCTAssertTrue(app.staticTexts["friend-name-countdown"].exists, "the name shows no countdown")
        report("friend-name", shared.shownText)
        let field = app.textFields["friend-input"]
        app.reveal(field)
        // Return adds, as the keyboard's Done key does; the keyboard may cover the Add button.
        app.type(name + "\n", into: field)
        let added = element(app, "friend-added", containing: peer)
        XCTAssertTrue(added.waitForExistence(timeout: 30), "the friend was not added:\n\(app.debugDescription)")
        app.tap(added.buttons["message-friend"])
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "composer").firstMatch.waitForExistence(timeout: 30), "the direct chat did not open")
    }

    /// Accepts TEST_FROM's invitation and blocks TEST_FROM from People in the room it opens. The
    /// invitation TEST_FROM sends next, to TEST_HIDDEN_ROOM, must not show. Once TEST_FROM is
    /// unblocked in Contacts, its invitation to TEST_SHOWN_ROOM shows.
    func testBlockMember() throws {
        let from = try value("TEST_FROM"), hidden = try value("TEST_HIDDEN_ROOM"), shown = try value("TEST_SHOWN_ROOM")
        let app = launch()
        openInvitedRoom(from: from, in: app)
        app.tap(app.buttons["People"])
        // A menu is a button on the iPhone and a menu button on the Mac.
        let more = app.descendants(matching: .any).matching(identifier: "member-actions").firstMatch
        XCTAssertTrue(more.waitForExistence(timeout: 30), "no member to block:\n\(app.debugDescription)")
        app.tap(more)
        app.choose("member-block", title: "Block…")
        app.choose("confirm-block", title: "Block")
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "member-blocked").firstMatch.waitForExistence(timeout: 20), "the member is not blocked")
        report("blocked", from)
        app.tap(app.buttons["Done"].firstMatch)
        backToRooms(app)
        XCTAssertFalse(element(app, "invitation", containing: hidden).waitForExistence(timeout: 60), "an invitation from a blocked person showed")
        open(app, sheet: "contacts")
        let row = element(app, "blocked-contact", containing: from)
        app.reveal(row)
        app.tap(row.buttons["unblock-contact"])
        XCTAssertTrue(row.waitForNonExistence(timeout: 20), "the person stayed blocked")
        report("unblocked", from)
        app.tap(app.buttons["Done"].firstMatch)
        XCTAssertTrue(element(app, "invitation", containing: shown).waitForExistence(timeout: 120), "the invitation after unblocking did not show:\n\(app.debugDescription)")
        XCTAssertFalse(element(app, "invitation", containing: hidden).exists, "the invitation sent while blocked came back")
    }

    /// Adds TEST_CONTACT by its link, creates the room TEST_ROOM and invites TEST_PEER from Add people.
    /// Once TEST_PEER accepts, this device lets them in and the open room names them at once.
    func testInviteContact() throws {
        let contact = try value("TEST_CONTACT"), peer = try value("TEST_PEER"), room = try value("TEST_ROOM")
        let app = launch()
        _ = addByLink(contact, peer: peer, in: app)
        app.tap(app.buttons["add-friend-done"])
        app.openSheet(menuItem: "New Room", button: "new-room")
        let title = app.descendants(matching: .any).matching(identifier: "room-title").firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        app.type(room, into: title)
        app.tap(app.buttons["create-room"])
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "composer").firstMatch.waitForExistence(timeout: 20), "the room did not open")
        app.tap(app.descendants(matching: .any).matching(identifier: "conversation-more").firstMatch)
        app.choose("add-people", title: "Add people")
        let pick = element(app, "pick-contact", containing: peer)
        XCTAssertTrue(pick.waitForExistence(timeout: 20), "the contact is not offered:\n\(app.debugDescription)")
        app.tap(pick)
        app.tap(app.buttons["invite-picked"])
        XCTAssertTrue(text(app, containing: "Invitation sent to \(peer)").waitForExistence(timeout: 30), "no confirmation:\n\(app.debugDescription)")
        report("invited", room)
        // The names under the room's title, with no relaunch: the peer, then this person.
        XCTAssertTrue(app.showing("\(peer), you").waitForExistence(timeout: 240), "the room does not list the peer let in:\n\(app.debugDescription)")
    }

    /// Accepts TEST_FROM's invitation, reports TEST_FROM's message TEST_LINE from its context menu
    /// for harassment with Also block on, and reads the notice that confirms both.
    func testReportMessage() throws {
        let from = try value("TEST_FROM"), line = try value("TEST_LINE")
        let app = launch()
        openInvitedRoom(from: from, in: app)
        let message = text(app, containing: line)
        XCTAssertTrue(message.waitForExistence(timeout: 120), "the message to report did not show")
        // The list settles on the new message before the long press, which a scroll would cancel.
        XCTAssertTrue(message.wait(for: \.isHittable, toEqual: true, timeout: 10))
        sleep(1)
        #if os(iOS)
        message.press(forDuration: 1.2)
        #else
        message.rightClick()
        #endif
        app.choose("report-message-action", title: "Report message")
        let reason = app.descendants(matching: .any).matching(identifier: "report-reason")
            .matching(NSPredicate(format: "label CONTAINS 'Harassment'")).firstMatch
        XCTAssertTrue(reason.waitForExistence(timeout: 10), "the report sheet did not open:\n\(app.debugDescription)")
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "report-message").firstMatch.exists, "the message is not quoted")
        app.tap(reason)
        app.type("Insults in the test room", into: app.descendants(matching: .any).matching(identifier: "report-details").firstMatch)
        app.tap(app.buttons["send-report"])
        XCTAssertTrue(text(app, containing: "Report sent. \(from) is blocked.").waitForExistence(timeout: 30), "no confirmation:\n\(app.debugDescription)")
        report("reported", from)
    }

    /// Deletes this device from the profile, past the confirmation, and lands on onboarding.
    func testDeleteDevice() throws {
        let app = launch()
        app.openSheet(menuItem: "Profile", button: "profile")
        let delete = app.buttons["delete-device"]
        app.reveal(delete)
        app.tap(delete)
        app.choose("confirm-delete-device", title: "Delete")
        XCTAssertTrue(app.textFields["name"].waitForExistence(timeout: 60), "onboarding did not show:\n\(app.debugDescription)")
        XCTAssertTrue(text(app, containing: "This device is deleted").waitForExistence(timeout: 10), "no notice")
        report("deleted", "yes")
    }

    /// Accepts the invitation from TEST_FROM, who is no contact, and answers in the room it opens.
    func testAcceptInvitation() throws {
        let from = try value("TEST_FROM"), answer = try value("TEST_ANSWER")
        let app = launch()
        openInvitedRoom(from: from, in: app)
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
        app.paste(link, into: app.textFields["device-link-field"])
        app.tap(app.buttons["ask-join-device"])
        let code = app.staticTexts["device-code"]
        XCTAssertTrue(code.waitForExistence(timeout: 30))
        report("device-code", code.shownText)
        XCTAssertTrue(app.staticTexts["device-joined"].waitForExistence(timeout: 120), "the other device did not let this one in:\n\(app.debugDescription)")
        app.tap(app.buttons["device-done"])
        open(app, sheet: "contacts")
        XCTAssertTrue(element(app, "contact", containing: contact).waitForExistence(timeout: 30), "the person's contact did not arrive:\n\(app.debugDescription)")
    }

    /// Accepts the invitation from `from` and opens the room it leads to, once its device let this one in.
    private func openInvitedRoom(from: String, in app: XCUIApplication) {
        let invitation = element(app, "invitation", containing: from)
        XCTAssertTrue(invitation.waitForExistence(timeout: 90), "the invitation did not show:\n\(app.debugDescription)")
        app.tap(invitation.buttons["accept-invitation"])
        // The room's row names the inviter; the invitation and the note that confirms the answer name them too.
        let room = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@ AND NOT (label CONTAINS 'invites') AND identifier != 'notice'", from)).firstMatch
        XCTAssertTrue(room.waitForExistence(timeout: 60), "the room did not open:\n\(app.debugDescription)")
        app.tap(room)
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "composer").firstMatch.waitForExistence(timeout: 30), "the conversation did not open")
    }

    /// Opens Add a friend from Contacts, adds the person of `link` and returns the card that shows them.
    private func addByLink(_ link: String, peer: String, in app: XCUIApplication) -> XCUIElement {
        open(app, sheet: "contacts")
        app.tap(app.buttons["add-friend"])
        let field = app.textFields["contact-link-field"]
        app.reveal(field)
        app.paste(link, into: field)
        field.typeText("\n")
        let added = element(app, "friend-added", containing: peer)
        XCTAssertTrue(added.waitForExistence(timeout: 30), "the contact did not show:\n\(app.debugDescription)")
        app.reveal(added)
        return added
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

    /// The iPhone shows the room list again from the bar's back button; the Mac shows it beside the room.
    private func backToRooms(_ app: XCUIApplication) {
        #if os(iOS)
        app.tap(app.navigationBars.buttons.element(boundBy: 0))
        XCTAssertTrue(app.buttons["new-room"].waitForExistence(timeout: 10), "the room list did not show")
        #endif
    }

    /// An element holding a text that contains `text`: the iPhone puts a text in its label, the Mac in its value.
    private func element(_ app: XCUIApplication, _ identifier: String, containing text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier)
            .containing(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", text, text)).firstMatch
    }

    /// A text that holds `text`, in a message, a card or the notice.
    private func text(_ app: XCUIApplication, containing text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", text, text)).firstMatch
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
