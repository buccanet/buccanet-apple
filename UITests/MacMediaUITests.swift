import XCTest

#if os(macOS)
/// The rules of media on the Mac: a file pasted into the composer goes out with its caption, and
/// forwarded from its own menu it reaches the other room as the file itself, caption included.
@MainActor
final class MacMediaUITests: XCTestCase {
    func testAFileForwardsWithItsBytesAndCaption() throws {
        let app = XCUIApplication.buccanet()
        app.launch()
        app.onboard(as: "File Tester")
        let stamp = String(Int(Date().timeIntervalSince1970) % 100_000)
        app.createGroup("Target \(stamp)")
        app.createGroup("Source \(stamp)")
        let name = "Agenda \(stamp).pdf"
        paste(file: name, into: app)
        let caption = app.descendants(matching: .any).matching(identifier: "preview-caption").firstMatch
        XCTAssertTrue(caption.waitForExistence(timeout: 30), "no preview for the pasted file")
        app.type("For Monday", into: caption)
        app.tap(app.buttons["preview-send"].firstMatch)
        let file = app.descendants(matching: .any).matching(identifier: "attachment-file").firstMatch
        XCTAssertTrue(file.waitForExistence(timeout: 60), "the file did not show")

        app.front()
        file.rightClick()
        let forward = app.menuItems["forward-message-action"]
        XCTAssertTrue(forward.waitForExistence(timeout: 10), "the file offers no Forward:\n\(app.debugDescription)")
        forward.click()
        let target = app.descendants(matching: .any).matching(identifier: "forward-room")
            .matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", "Target \(stamp)", "Target \(stamp)")).firstMatch
        XCTAssertTrue(target.waitForExistence(timeout: 10), "the forward list does not show the room")
        app.tap(target)
        app.tap(app.buttons["forward-send"])

        app.tap(app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Target \(stamp)")).firstMatch)
        let forwarded = app.descendants(matching: .any).matching(identifier: "attachment-file")
            .matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", name, name)).firstMatch
        XCTAssertTrue(forwarded.waitForExistence(timeout: 30), "the file itself did not reach the room")
        XCTAssertTrue(app.showing("For Monday").exists, "the caption did not go with the file")
    }

    private func paste(file name: String, into app: XCUIApplication) {
        let url = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(name)
        var bytes = Data(count: 200_000)
        bytes.withUnsafeMutableBytes { _ = SecRandomCopyBytes(kSecRandomDefault, $0.count, $0.baseAddress!) }
        try? bytes.write(to: url)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects([url as NSURL])
        let composer = app.descendants(matching: .any).matching(identifier: "composer").firstMatch
        XCTAssertTrue(composer.waitForExistence(timeout: 15), "the room did not open")
        app.tap(composer)
        composer.typeKey("v", modifierFlags: .command)
    }
}
#endif
