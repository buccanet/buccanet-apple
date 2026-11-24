import XCTest

/// Drives the iOS app like a person: create a device, a room, and send a message.
@MainActor
final class BuccanetUITests: XCTestCase {
    func testCreateRoomAndSend() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ApplePersistenceIgnoreState", "YES"]
        app.launch()
        app.activate()
        let name = app.textFields["name"]
        if name.waitForExistence(timeout: 10) {
            name.tap()
            name.typeText("Apple Tester")
            app.buttons["start"].tap()
        }
        #if os(macOS)
        XCTAssertTrue(app.staticTexts["Pick a room"].waitForExistence(timeout: 20))
        app.menuBars.menuBarItems["File"].click()
        app.menuItems["New Room"].click()
        #else
        XCTAssertTrue(app.buttons["new-room"].waitForExistence(timeout: 20))
        app.buttons["new-room"].tap()
        #endif
        let title = app.descendants(matching: .any).matching(identifier: "room-title").firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        title.tap()
        title.typeText("iPhone room")
        app.buttons["create-room"].tap()
        let composer = app.descendants(matching: .any).matching(identifier: "composer").firstMatch
        guard composer.waitForExistence(timeout: 15) else {
            XCTFail("conversation did not open:\n\(app.windows.firstMatch.debugDescription)")
            return
        }
        composer.tap()
        composer.typeText("Hello from the iPhone")
        app.buttons["send"].tap()
        XCTAssertTrue(app.staticTexts["Hello from the iPhone"].waitForExistence(timeout: 15))
    }
}

/// Joins a room created elsewhere (CLI or web) from the invite in TEST_INVITE, reads the
/// history share, and replies. Run by `.tmp/e2e/ios-cross.sh`.
@MainActor
final class BuccanetCrossPlatformTests: XCTestCase {
    func testJoinByLinkAndReply() throws {
        let invite = try XCTUnwrap(ProcessInfo.processInfo.environment["TEST_INVITE"], "TEST_INVITE is required")
        let app = XCUIApplication()
        app.launch()
        let name = app.textFields["name"]
        if name.waitForExistence(timeout: 10) {
            name.tap()
            name.typeText("Iphone")
            app.buttons["start"].tap()
        }
        XCTAssertTrue(app.buttons["join"].waitForExistence(timeout: 20))
        app.buttons["join"].tap()
        let field = app.textFields["invite-link"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(invite)
        app.buttons["Ask to join"].tap()
        let room = app.staticTexts["Cross platform"]
        XCTAssertTrue(room.waitForExistence(timeout: 30))
        room.tap()
        XCTAssertTrue(app.staticTexts["Before the iPhone joined"].waitForExistence(timeout: 20))
        let composer = app.descendants(matching: .any).matching(identifier: "composer").firstMatch
        XCTAssertTrue(composer.waitForExistence(timeout: 10))
        composer.tap()
        composer.typeText("The iPhone read your history")
        app.buttons["send"].tap()
        XCTAssertTrue(app.staticTexts["The iPhone read your history"].waitForExistence(timeout: 15))
    }
}
