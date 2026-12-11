import XCTest

/// The rules of writing in a room, on the iPhone and the Mac: texts sent in a row keep their
/// order and show at once, and a draft stays with its room, shows in the room list, and comes back
/// when the room opens again.
@MainActor
final class ConversationUITests: XCTestCase {
    func testRapidSendsKeepTheirOrderAndADraftStaysWithItsRoom() throws {
        let app = XCUIApplication.buccanet()
        app.launch()
        app.onboard(as: "Order Tester")
        let stamp = String(Int(Date().timeIntervalSince1970) % 100_000)
        createRoom("Drafts \(stamp)", in: app)

        let composer = app.descendants(matching: .any).matching(identifier: "composer").firstMatch
        for index in 1...3 {
            app.type("Line \(index) of \(stamp)", into: composer)
            app.send()
        }
        let lines = (1...3).map { app.showing("Line \($0) of \(stamp)") }
        for line in lines { XCTAssertTrue(line.waitForExistence(timeout: 10), "a sent text did not show at once") }
        XCTAssertLessThan(lines[0].frame.minY, lines[1].frame.minY, "the texts left in the order they were written")
        XCTAssertLessThan(lines[1].frame.minY, lines[2].frame.minY, "the texts left in the order they were written")
        XCTAssertFalse((composer.value as? String ?? "").contains("Line 3"), "the composer emptied after each send")

        app.type("Unsent \(stamp)", into: composer)
        // The core keeps a draft once typing pauses.
        sleepBriefly()
        createRoom("Other \(stamp)", in: app)
        XCTAssertFalse(app.showing("Unsent \(stamp)").exists, "the draft followed into another room")

        openRoomList(app)
        let draftRow = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Unsent \(stamp)")).firstMatch
        XCTAssertTrue(draftRow.waitForExistence(timeout: 10), "the room list shows no draft:\n\(app.debugDescription)")
        app.tap(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Drafts \(stamp)")).firstMatch)
        XCTAssertTrue(app.showing("Unsent \(stamp)").waitForExistence(timeout: 10), "the draft did not come back with its room")
    }

    private func createRoom(_ title: String, in app: XCUIApplication) {
        openRoomList(app)
        app.openSheet(menuItem: "New Room", button: "new-room")
        let field = app.descendants(matching: .any).matching(identifier: "room-title").firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        app.type(title, into: field)
        app.tap(app.buttons["create-room"])
        let composer = app.descendants(matching: .any).matching(identifier: "composer").firstMatch
        XCTAssertTrue(composer.waitForExistence(timeout: 15), "the new room did not open")
    }

    /// The iPhone shows the list once the person goes back from a room; the Mac always shows it.
    private func openRoomList(_ app: XCUIApplication) {
        #if os(iOS)
        let back = app.navigationBars.buttons.element(boundBy: 0)
        if !app.buttons["new-room"].exists, back.exists { back.tap() }
        #endif
    }

    private func sleepBriefly() {
        let paused = expectation(description: "typing paused")
        paused.isInverted = true
        wait(for: [paused], timeout: 1.5)
    }
}
