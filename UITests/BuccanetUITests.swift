import XCTest

/// Drives the iOS app like a person: create a device, a room, and send a message.
@MainActor
final class BuccanetUITests: XCTestCase {
    func testCreateRoomAndSend() throws {
        let app = XCUIApplication.buccanet()
        app.launch()
        // A device the relay forgot comes back to onboarding with this notice.
        if app.staticTexts["forgotten"].waitForExistence(timeout: 10) {
            print("onboarding after a forgotten device: \(app.staticTexts["forgotten"].label)")
        }
        app.onboard(as: "Apple Tester")
        app.createGroup("iPhone room")
        let composer = app.descendants(matching: .any).matching(identifier: "composer").firstMatch
        guard composer.waitForExistence(timeout: 15) else {
            XCTFail("conversation did not open:\n\(app.windows.firstMatch.debugDescription)")
            return
        }
        app.type("Hello from the iPhone", into: composer)
        app.send()
        XCTAssertTrue(app.showing("Hello from the iPhone").waitForExistence(timeout: 15), "the message did not show:\n\(app.windows.firstMatch.debugDescription)")
    }
}

/// Joins a room created elsewhere (CLI or web) from the invite in TEST_INVITE, opens it by its
/// title (TEST_ROOM_TITLE), waits for a line of its history (TEST_HISTORY), and replies. When
/// TEST_REPLY is set, it then waits for that text, which the other side sends once it reads the
/// reply. The variables reach the test through xcodebuild's TEST_RUNNER_ prefix. The invite is
/// typed whole, with the fragment that carries the admins' request keys.
@MainActor
final class BuccanetCrossPlatformTests: XCTestCase {
    func testJoinByLinkAndReply() throws {
        let environment = ProcessInfo.processInfo.environment
        let invite = try XCTUnwrap(environment["TEST_INVITE"], "TEST_INVITE is required")
        let title = try XCTUnwrap(environment["TEST_ROOM_TITLE"], "TEST_ROOM_TITLE is required")
        let history = try XCTUnwrap(environment["TEST_HISTORY"], "TEST_HISTORY is required")
        let app = XCUIApplication.buccanet()
        app.launch()
        app.onboard(as: "Iphone")
        app.openSheet(menuItem: "Join Room", button: "join")
        let field = app.textFields["invite-link"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        app.paste(invite, into: field)
        app.tap(app.buttons["Ask to join"])
        // The Mac sidebar folds a row into one button whose label holds the title and the last line.
        let room = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
        XCTAssertTrue(room.waitForExistence(timeout: 30))
        app.tap(room)
        XCTAssertTrue(app.staticTexts[history].waitForExistence(timeout: 20))
        let composer = app.descendants(matching: .any).matching(identifier: "composer").firstMatch
        XCTAssertTrue(composer.waitForExistence(timeout: 10))
        app.type("The iPhone read your history", into: composer)
        app.send()
        XCTAssertTrue(app.showing("The iPhone read your history").waitForExistence(timeout: 15), "the reply did not show:\n\(app.windows.firstMatch.debugDescription)")
        if let reply = environment["TEST_REPLY"] {
            XCTAssertTrue(app.showing(reply).waitForExistence(timeout: 30))
        }
        // With TEST_ADD_CONTACT, the app adds the room's other person from People, which then offers Message.
        if environment["TEST_ADD_CONTACT"] != nil {
            app.tap(app.buttons["People"])
            let add = app.buttons["member-add-contact"].firstMatch
            XCTAssertTrue(add.waitForExistence(timeout: 30), "no member to add")
            app.tap(add)
            XCTAssertTrue(app.buttons["member-message"].firstMatch.waitForExistence(timeout: 20), "the member did not become a contact")
        }
    }
}

extension XCUIApplication {
    /// The app under test with the Keychain service of test runs, so the person's own device is
    /// never touched. TEST_FRESH=1 (TEST_RUNNER_TEST_FRESH for xcodebuild) starts it with no device.
    /// The Mac app ignores the window state an earlier launch saved: a launch from a test gets no
    /// open event from the Dock, so a saved state without a window would leave it windowless.
    static func buccanet() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-ApplePersistenceIgnoreState", "YES"]
        app.launchEnvironment["BUCCANET_TEST_KEYCHAIN"] = "1"
        if ProcessInfo.processInfo.environment["TEST_FRESH"] == "1" {
            app.launchEnvironment["BUCCANET_TEST_FRESH"] = "1"
        }
        return app
    }

    /// A Mac click lands on whichever window is on top at that point of the screen, and typing
    /// needs the app to hold the keyboard, so the app comes to the front before each event.
    func front() {
        #if os(macOS)
        activate()
        XCTAssertTrue(wait(for: .runningForeground, timeout: 5))
        #endif
    }

    func tap(_ element: XCUIElement) {
        front()
        #if os(macOS)
        element.click()
        #else
        element.tap()
        #endif
    }

    /// Replaces what the field holds: the Mac join sheet fills in an invite found on the clipboard.
    /// On the iPhone the keyboard must be up before typing, since its arrival moves the buttons
    /// under the field after their position was read.
    /// Types in place of what the field holds.
    func type(_ text: String, into field: XCUIElement) {
        tap(field)
        #if os(macOS)
        // A field that just appeared may take the keyboard a moment after the click.
        for _ in 0..<3 where (field.value(forKey: "hasKeyboardFocus") as? Bool) != true {
            sleep(1)
            tap(field)
        }
        field.typeKey("a", modifierFlags: .command)
        #else
        XCTAssertTrue(keyboards.firstMatch.waitForExistence(timeout: 5))
        #endif
        field.typeText(text)
    }

    /// Puts a link in the field through the clipboard, as a person pastes one they copied: a
    /// contact link runs past a thousand characters, which take minutes to type key by key.
    func paste(_ link: String, into field: XCUIElement) {
        #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(link, forType: .string)
        tap(field)
        field.typeKey("a", modifierFlags: .command)
        field.typeKey("v", modifierFlags: .command)
        #else
        UIPasteboard.general.string = link
        tap(field)
        XCTAssertTrue(keyboards.firstMatch.waitForExistence(timeout: 5))
        field.press(forDuration: 1)
        let paste = menuItems["Paste"].exists ? menuItems["Paste"] : buttons["Paste"]
        XCTAssertTrue(paste.waitForExistence(timeout: 5), "no Paste in the edit menu:\n\(debugDescription)")
        paste.tap()
        // iOS asks once before an app reads what another app copied.
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow Paste"]
        if allow.waitForExistence(timeout: 3) { allow.tap() }
        #endif
    }

    /// Creates a device named `name` when the app shows onboarding. Return starts, as a person
    /// does; Start is the fallback when the keyboard kept the key.
    func onboard(as name: String) {
        #if os(macOS)
        // A Mac with several displays could open the window on one the clicks cannot reach.
        let window = windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 20), "no window")
        let main = NSScreen.screens.first?.frame.size ?? .zero
        XCTAssertTrue(window.frame.minX >= 0 && window.frame.minY >= 0 && window.frame.maxX <= main.width + 1
            && window.frame.maxY <= main.height + 1, "the window is not on the main display: \(window.frame)")
        #endif
        let field = textFields["name"]
        guard field.waitForExistence(timeout: 10) else { return allowNotifications() }
        type(name + "\n", into: field)
        if !buttons["new-room"].waitForExistence(timeout: 5), buttons["start"].exists {
            tap(buttons["start"])
        }
        XCTAssertTrue(buttons["new-room"].waitForExistence(timeout: 30), "onboarding did not finish:\n\(debugDescription)")
        allowNotifications()
    }

    /// Taps Send once it is enabled: the button stays disabled until the typed text reaches the composer's state.
    func send() {
        let button = buttons["send"]
        XCTAssertTrue(button.wait(for: \.isEnabled, toEqual: true, timeout: 5), "Send stayed disabled")
        tap(button)
    }

    /// Any element showing the text: selectable text is a static text on the iPhone and a text view on the Mac.
    func showing(_ text: String) -> XCUIElement {
        descendants(matching: .any).matching(NSPredicate(format: "label == %@ OR value == %@", text, text)).firstMatch
    }

    /// The iPhone asks once, after the device is ready, to send notifications; the tests allow it.
    /// The Mac asks from a notification banner, which leaves the window usable.
    func allowNotifications() {
        #if os(iOS)
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons["Allow"]
        if allow.waitForExistence(timeout: 8) { allow.tap() }
        #endif
    }

    /// Scrolls a list until the element is on screen: a long sheet, such as Add a friend, draws
    /// its lower sections only once they come into view. On the Mac the element must clear the
    /// sheet's edges, where its bottom bar covers the form.
    func reveal(_ element: XCUIElement) {
        #if os(macOS)
        // A sheet's list may be a table or an outline, not a scroll view: the sheet's own scrolling
        // area turns, whichever kind it is.
        let scrolling = NSPredicate(format: "elementType IN %@", [
            XCUIElement.ElementType.scrollView, .table, .outline,
        ].map(\.rawValue))
        let sheet = sheets.firstMatch.exists
        let area = sheet ? sheets.firstMatch.descendants(matching: .any).matching(scrolling).firstMatch : scrollViews.firstMatch
        // What shows is the sheet's frame; a table's own frame runs as tall as its content.
        let window = sheet ? sheets.firstMatch : area
        for _ in 0..<12 {
            let visible = window.frame.insetBy(dx: 0, dy: 50)
            if element.exists && visible.contains(element.frame) { break }
            area.scroll(byDeltaX: 0, deltaY: element.exists && element.frame.minY < visible.minY ? 160 : -160)
        }
        #else
        for _ in 0..<8 where !(element.exists && element.isHittable) {
            let list = collectionViews.firstMatch.exists ? collectionViews.firstMatch : tables.firstMatch
            list.swipeUp(velocity: .slow)
        }
        #endif
        XCTAssertTrue(element.waitForExistence(timeout: 5), "the element did not come into view:\n\(debugDescription)")
    }

    /// Picks a menu item or an alert button by its identifier, or by its title where the system
    /// drops the identifier, as a Mac alert does.
    func choose(_ identifier: String, title: String) {
        let item = descendants(matching: .any).matching(NSPredicate(format: "identifier == %@ OR label == %@ OR title == %@", identifier, title, title))
            .matching(NSPredicate(format: "elementType == %d OR elementType == %d", XCUIElement.ElementType.button.rawValue, XCUIElement.ElementType.menuItem.rawValue))
            .firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 10), "no \(title) to choose:\n\(debugDescription)")
        tap(item)
    }

    /// Makes a group through its steps: the people picked by name, then the name, then Create
    /// with the settings as they stand.
    func createGroup(_ title: String, with people: [String] = []) {
        openSheet(menuItem: "New Room", button: "new-room")
        // A menu click the window was not ready for opens nothing; the sheet is asked for again.
        if !buttons["group-next"].waitForExistence(timeout: 10) {
            openSheet(menuItem: "New Room", button: "new-room")
        }
        XCTAssertTrue(buttons["group-next"].waitForExistence(timeout: 10), "New group did not open:\n\(debugDescription)")
        for person in people {
            let row = descendants(matching: .any).matching(identifier: "pick-contact")
                .matching(NSPredicate(format: "label CONTAINS %@", person)).firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 20), "\(person) is not offered")
            tap(row)
        }
        tap(buttons["group-next"])
        let field = descendants(matching: .any).matching(identifier: "room-title").firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10), "no name field")
        type(title, into: field)
        tap(buttons["group-next"])
        XCTAssertTrue(buttons["create-room"].waitForExistence(timeout: 10), "no Create")
        tap(buttons["create-room"])
    }

    /// Opens a sheet from the File menu on the Mac and from the room list's toolbar on the iPhone.
    func openSheet(menuItem: String, button: String) {
        #if os(macOS)
        // The window is ready once its toolbar shows, whether or not a room is open.
        XCTAssertTrue(buttons["new-room"].waitForExistence(timeout: 20))
        tap(menuBars.menuBarItems["File"])
        tap(menuItems[menuItem])
        #else
        // Contacts and Settings are tabs on the iPhone.
        let tabs = ["contacts": "Contacts", "profile": "Settings"]
        if let tab = tabs[button] {
            XCTAssertTrue(tabBars.buttons[tab].waitForExistence(timeout: 20), "no \(tab) tab")
            tabBars.buttons[tab].tap()
            return
        }
        XCTAssertTrue(buttons[button].waitForExistence(timeout: 20))
        tap(buttons[button])
        #endif
    }
}

extension XCUIElement {
    /// What an element shows: the iPhone puts a text in its label, the Mac in its value.
    var shownText: String {
        label.isEmpty ? (value as? String ?? "") : label
    }
}
