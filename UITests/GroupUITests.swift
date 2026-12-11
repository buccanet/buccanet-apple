import XCTest

/// Making a group in steps: going back keeps what was written and chosen, and Create opens the
/// room under its name.
@MainActor
final class GroupUITests: XCTestCase {
    func testBackKeepsEveryChoiceAndCreateOpensTheRoom() throws {
        let app = XCUIApplication.buccanet()
        app.launch()
        app.onboard(as: "Group Tester")
        let stamp = String(Int(Date().timeIntervalSince1970) % 100_000)
        app.openSheet(menuItem: "New Room", button: "new-room")
        app.tap(app.buttons["group-next"])
        let name = app.descendants(matching: .any).matching(identifier: "room-title").firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        app.type("Trip \(stamp)", into: name)
        let about = app.descendants(matching: .any).matching(identifier: "group-description").firstMatch
        app.type("Plans for the weekend", into: about)
        app.tap(app.buttons["group-next"])
        XCTAssertTrue(app.buttons["create-room"].waitForExistence(timeout: 10), "no settings step")
        back(app)
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        XCTAssertEqual(name.value as? String, "Trip \(stamp)", "the name did not survive Back")
        XCTAssertEqual(about.value as? String, "Plans for the weekend", "the description did not survive Back")
        back(app)
        XCTAssertTrue(app.buttons["group-next"].waitForExistence(timeout: 10), "no people step")
        app.tap(app.buttons["group-next"])
        XCTAssertEqual(name.value as? String, "Trip \(stamp)", "the name did not survive going back to the people")
        app.tap(app.buttons["group-next"])
        app.tap(app.buttons["create-room"])
        let composer = app.descendants(matching: .any).matching(identifier: "composer").firstMatch
        XCTAssertTrue(composer.waitForExistence(timeout: 20), "the group did not open")
        XCTAssertTrue(app.showing("Trip \(stamp)").waitForExistence(timeout: 10), "the room is not titled with the name")
    }

    private func back(_ app: XCUIApplication) {
        #if os(iOS)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        #else
        let back = app.sheets.firstMatch.buttons.matching(NSPredicate(format: "label == 'Back' OR identifier == 'BackButton'")).firstMatch
        app.tap(back.exists ? back : app.sheets.firstMatch.buttons.element(boundBy: 0))
        #endif
    }
}
