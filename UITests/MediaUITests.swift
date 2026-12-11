import XCTest

#if os(iOS)
/// The rules of sending media on the iPhone: photos picked together leave as one album under the
/// one caption written, a voice message slid to the cancel mark is never sent while one let go
/// is, and a recording left unsent stays as the room's draft until it is sent. The simulator's library needs photos (`xcrun simctl addmedia`) and the app the microphone
/// (`xcrun simctl privacy <device> grant microphone chat.buccanet`).
@MainActor
final class MediaUITests: XCTestCase {
    func testPhotosPickedTogetherLeaveAsOneAlbumWithTheirCaption() throws {
        let app = launchInNewRoom("Album")
        app.tap(app.buttons["composer-attach"])
        app.tap(app.buttons["attach-gallery"])
        let photos = app.images.matching(NSPredicate(format: "label BEGINSWITH 'Photo'"))
        XCTAssertTrue(photos.element(boundBy: 1).waitForExistence(timeout: 120), "the library holds no photos")
        photos.element(boundBy: 0).tap()
        photos.element(boundBy: 1).tap()
        app.buttons["Add"].tap()
        let caption = app.textFields["preview-caption"]
        XCTAssertTrue(caption.waitForExistence(timeout: 30), "the preview did not open")
        app.type("Two at once", into: caption)
        app.tap(app.buttons["preview-send"])
        XCTAssertTrue(app.showing("Two at once").waitForExistence(timeout: 60), "the caption did not show")
        let tiles = app.buttons.matching(identifier: "attachment-image")
        XCTAssertTrue(tiles.element(boundBy: 1).waitForExistence(timeout: 30), "the album did not show both photos")
        XCTAssertEqual(tiles.count, 2, "one album, no photo sent twice")
        XCTAssertEqual(app.staticTexts.matching(NSPredicate(format: "label == %@", "Two at once")).count, 1, "one message carries the caption")
    }

    func testAVoiceMessageSlidToCancelIsNotSentAndOneLetGoIs() throws {
        let app = launchInNewRoom("Voice")
        let mic = app.descendants(matching: .any)["composer-mic"]
        XCTAssertTrue(mic.waitForExistence(timeout: 10))
        let start = mic.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 1.5, thenDragTo: start.withOffset(CGVector(dx: -200, dy: 0)))
        let voices = app.descendants(matching: .any).matching(identifier: "voice-message")
        XCTAssertFalse(voices.firstMatch.waitForExistence(timeout: 5), "a cancelled recording was sent")
        mic.press(forDuration: 2.5)
        XCTAssertTrue(voices.firstMatch.waitForExistence(timeout: 30), "the recording let go was not sent")
        XCTAssertEqual(voices.count, 1)
    }

    func testARecordingLeftUnsentStaysAsTheRoomsDraft() throws {
        let app = launchInNewRoom("Draft")
        let mic = app.descendants(matching: .any)["composer-mic"]
        XCTAssertTrue(mic.waitForExistence(timeout: 10))
        let start = mic.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        // Slid up to the lock, the recording goes on hands free.
        start.press(forDuration: 1.5, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -160)))
        XCTAssertTrue(app.buttons["voice-stop"].waitForExistence(timeout: 10), "the recording did not lock")
        sleep(2)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let room = app.descendants(matching: .any).matching(identifier: "room-draft").matching(NSPredicate(format: "label CONTAINS 'Voice message'")).firstMatch
        XCTAssertTrue(room.waitForExistence(timeout: 10), "the room list shows no voice draft")
        app.tap(room)
        XCTAssertTrue(app.buttons["voice-send"].waitForExistence(timeout: 10), "the draft did not come back")
        app.tap(app.buttons["voice-send"])
        let voices = app.descendants(matching: .any).matching(identifier: "voice-message")
        XCTAssertTrue(voices.firstMatch.waitForExistence(timeout: 30), "the draft was not sent")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Voice message 0:'")).firstMatch.waitForExistence(timeout: 5),
                       "the draft stayed after sending")
    }

    private func launchInNewRoom(_ title: String) -> XCUIApplication {
        let app = XCUIApplication.buccanet()
        app.launch()
        app.onboard(as: "Media Tester")
        app.createGroup("\(title) \(Int(Date().timeIntervalSince1970) % 100_000)")
        XCTAssertTrue(app.descendants(matching: .any)["composer-attach"].waitForExistence(timeout: 15), "the new room did not open")
        return app
    }
}
#endif
