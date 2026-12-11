import XCTest

/// The rules of organizing rooms, on the iPhone and the Mac: a room marked unread is the one the
/// Unread filter keeps, an archived room leaves the list for the archive and comes back when
/// unarchived, and a pinned room shows its mark.
@MainActor
final class OrganizingUITests: XCTestCase {
    func testFiltersArchiveAndPins() throws {
        let app = XCUIApplication.buccanet()
        app.launch()
        app.onboard(as: "Order Tester")
        let stamp = String(Int(Date().timeIntervalSince1970) % 100_000)
        let (kept, archived) = ("Kept \(stamp)", "Shelved \(stamp)")
        createRoom(kept, in: app)
        createRoom(archived, in: app)
        openRoomList(app)

        act(on: kept, "room-mark", title: "Mark as unread", in: app)
        XCTAssertTrue(app.descendants(matching: .any)["marked-unread"].waitForExistence(timeout: 10), "the marked room shows no dot")
        app.tap(app.buttons["filter-unread"])
        XCTAssertTrue(row(kept, in: app).waitForExistence(timeout: 5), "the Unread filter left out the marked room")
        XCTAssertFalse(row(archived, in: app).exists, "the Unread filter kept a read room")
        app.tap(app.buttons["filter-all"])

        act(on: archived, "room-archive", title: "Archive", in: app)
        let entry = app.descendants(matching: .any)["archived-entry"]
        XCTAssertTrue(entry.waitForExistence(timeout: 10), "no Archived entry")
        XCTAssertTrue(row(archived, in: app).waitForNonExistence(timeout: 5), "the archived room stayed in the list")
        app.tap(entry)
        XCTAssertTrue(row(archived, in: app).waitForExistence(timeout: 5), "the archive does not hold the room")
        act(on: archived, "room-archive", title: "Unarchive", in: app)
        app.tap(app.buttons["archive-back"])
        XCTAssertTrue(row(archived, in: app).waitForExistence(timeout: 10), "the unarchived room did not come back")

        act(on: archived, "room-pin", title: "Pin", in: app)
        XCTAssertTrue(app.descendants(matching: .any)["room-pinned"].waitForExistence(timeout: 10), "the pinned room shows no mark")
    }

    /// Opens a room's menu, a long press on the iPhone and a secondary click on the Mac, and picks an action.
    private func act(on name: String, _ identifier: String, title: String, in app: XCUIApplication) {
        let target = row(name, in: app)
        XCTAssertTrue(target.waitForExistence(timeout: 10), "no row \(name)")
        app.front()
        #if os(macOS)
        target.rightClick()
        #else
        target.press(forDuration: 1.2)
        #endif
        app.choose(identifier, title: title)
    }

    private func row(_ name: String, in app: XCUIApplication) -> XCUIElement {
        #if os(macOS)
        app.outlines.firstMatch.cells.containing(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", name, name)).firstMatch
        #else
        app.cells.containing(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
        #endif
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
}
