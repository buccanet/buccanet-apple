import XCTest

/// The rules of writing in a room, on the iPhone and the Mac: texts sent in a row keep their
/// order and show at once, a draft stays with its room, shows in the room list, and comes back
/// when the room opens again, messages chosen together go to the room they are forwarded to, and a
/// send survives the app being killed.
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

    func testSelectedMessagesForwardToTheChosenRoom() throws {
        let app = XCUIApplication.buccanet()
        app.launch()
        app.onboard(as: "Forward Tester")
        let stamp = String(Int(Date().timeIntervalSince1970) % 100_000)
        createRoom("Target \(stamp)", in: app)
        createRoom("Source \(stamp)", in: app)
        let composer = app.descendants(matching: .any).matching(identifier: "composer").firstMatch
        for index in 1...2 {
            app.type("Note \(index) of \(stamp)", into: composer)
            app.send()
        }
        let first = app.showing("Note 1 of \(stamp)"), second = app.showing("Note 2 of \(stamp)")
        XCTAssertTrue(second.waitForExistence(timeout: 10), "the notes did not show")
        startSelecting(first, in: app)
        app.tap(second)
        // The count is a label on the iPhone and a value on the Mac.
        let two = app.staticTexts.matching(identifier: "selection-count")
            .matching(NSPredicate(format: "label == %@ OR value == %@", "2 selected", "2 selected")).firstMatch
        XCTAssertTrue(two.waitForExistence(timeout: 5), "the second note did not join the selection")
        app.tap(app.buttons["selection-forward"])
        let target = app.descendants(matching: .any).matching(identifier: "forward-room")
            .matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", "Target \(stamp)", "Target \(stamp)")).firstMatch
        XCTAssertTrue(target.waitForExistence(timeout: 10), "the forward list does not show the room:\n\(app.debugDescription)")
        app.tap(target)
        app.tap(app.buttons["forward-send"])
        XCTAssertTrue(app.buttons["selection-forward"].waitForNonExistence(timeout: 10), "the selection stayed after forwarding")
        openRoomList(app)
        app.tap(app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Target \(stamp)")).firstMatch)
        XCTAssertTrue(app.showing("Note 2 of \(stamp)").waitForExistence(timeout: 15), "the forwarded notes did not reach the room")
        XCTAssertTrue(app.showing("Note 1 of \(stamp)").exists, "one forwarded note is missing")
    }

    /// A text sent just before the app is killed is still there, with its clock or its ticks, when
    /// the app opens again; on the iPhone a draft stays through a rotation.
    func testASendSurvivesAKillAndADraftARotation() throws {
        let app = XCUIApplication.buccanet()
        app.launch()
        app.onboard(as: "Kill Tester")
        let stamp = String(Int(Date().timeIntervalSince1970) % 100_000)
        createRoom("Kept \(stamp)", in: app)
        let composer = app.descendants(matching: .any).matching(identifier: "composer").firstMatch
        #if os(iOS)
        app.type("Half written \(stamp)", into: composer)
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(((composer.value as? String) ?? "").contains("Half written \(stamp)"), "the draft went with the rotation")
        XCUIDevice.shared.orientation = .portrait
        composer.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 30))
        #endif
        app.type("Sent then killed \(stamp)", into: composer)
        app.send()
        // Killed once the text left the composer for the outbox, before the relay answers.
        let emptied = XCTNSPredicateExpectation(predicate: NSPredicate(format: "NOT (value CONTAINS 'Sent then killed')"), object: composer)
        XCTAssertEqual(XCTWaiter.wait(for: [emptied], timeout: 5), .completed, "the text stayed in the composer")
        app.terminate()
        // The same device opens again: a fresh start would wipe what the test looks for.
        app.launchEnvironment["BUCCANET_TEST_FRESH"] = nil
        app.launch()
        openRoomList(app)
        app.tap(app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Kept \(stamp)")).firstMatch)
        let field = app.descendants(matching: .any).matching(identifier: "composer").firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 20), "the room did not open")
        XCTAssertFalse("\(field.value ?? "")".contains("Sent then killed"), "the text came back as a draft, not as a message")
        let bubble = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@ OR value == %@", "Sent then killed \(stamp)", "Sent then killed \(stamp)"))
            .matching(NSPredicate(format: "identifier != 'composer'")).firstMatch
        XCTAssertTrue(bubble.waitForExistence(timeout: 20), "the text sent before the kill is gone")
    }

    /// Select from a message's actions: a long press on the iPhone, a secondary click on the Mac.
    private func startSelecting(_ message: XCUIElement, in app: XCUIApplication) {
        #if os(macOS)
        app.front()
        message.rightClick()
        let item = app.menuItems["select-message-action"]
        XCTAssertTrue(item.waitForExistence(timeout: 10), "no Select in the menu")
        item.click()
        #else
        message.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.3)).press(forDuration: 0.7)
        app.tap(app.buttons["select-message-action"])
        // The actions fade out first; a tap meanwhile lands on them.
        let actions = app.descendants(matching: .any).matching(identifier: "message-actions-close").firstMatch
        XCTAssertTrue(actions.waitForNonExistence(timeout: 5), "the actions stayed open")
        #endif
        XCTAssertTrue(app.staticTexts["selection-count"].waitForExistence(timeout: 5), "selecting did not start")
    }

    private func createRoom(_ title: String, in app: XCUIApplication) {
        openRoomList(app)
        app.createGroup(title)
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
