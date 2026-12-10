#if os(macOS)
import XCTest

/// App Review refused the Mac app on 9 December 2026 because a closed main window had no menu item
/// to reopen it (Guideline 4). The app stays open with the window closed, and both the Window menu
/// and the File menu bring the window back.
@MainActor
final class WindowUITests: XCTestCase {
    func testMenusReopenTheClosedWindow() throws {
        let app = XCUIApplication.buccanet()
        app.launch()
        let window = app.windows["Buccanet"]
        XCTAssertTrue(window.waitForExistence(timeout: 20))

        close(window, of: app)
        let windowMenu = app.menuBars.menuBarItems["Window"]
        app.tap(windowMenu)
        app.tap(windowMenu.menuItems["Buccanet"])
        XCTAssertTrue(window.waitForExistence(timeout: 5), "the Window menu did not reopen the window")

        close(window, of: app)
        let fileMenu = app.menuBars.menuBarItems["File"]
        app.tap(fileMenu)
        app.tap(fileMenu.menuItems["New Room"])
        XCTAssertTrue(window.waitForExistence(timeout: 5), "New Room did not reopen the window")
    }

    private func close(_ window: XCUIElement, of app: XCUIApplication) {
        app.front()
        window.typeKey("w", modifierFlags: .command)
        XCTAssertTrue(window.waitForNonExistence(timeout: 5), "the window did not close")
        XCTAssertEqual(app.state, .runningForeground, "the app quit when its window closed")
    }
}
#endif
