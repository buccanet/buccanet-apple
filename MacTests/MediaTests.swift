import CoreGraphics
import UniformTypeIdentifiers
import XCTest
@testable import BuccanetMac

/// The rules of preparing media that hold without a relay: image sizes and thumbnails, edits that
/// keep strokes in place, the waveform's points, and how captions group items into messages.
final class MediaTests: XCTestCase {
    private func image(width: Int, height: Int) throws -> CGImage {
        let context = try XCTUnwrap(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        // A noisy picture compresses poorly, as a photo does.
        for y in stride(from: 0, to: height, by: 8) {
            for x in stride(from: 0, to: width, by: 8) {
                context.setFillColor(red: CGFloat((x * 7 + y * 3) % 255) / 255, green: CGFloat((x * y) % 255) / 255, blue: 0.4, alpha: 1)
                context.fill(CGRect(x: x, y: y, width: 8, height: 8))
            }
        }
        return try XCTUnwrap(context.makeImage())
    }

    func testAPhotoIsSentAt1600PixelsOr3000InHDWithASmallThumbnail() throws {
        let photo = try image(width: 4000, height: 3000)
        let standard = try XCTUnwrap(ImagePreparation.prepare(photo, hd: false))
        XCTAssertEqual(max(standard.width, standard.height), 1600)
        XCTAssertEqual(standard.height, 1200, "the proportions stay")
        let hd = try XCTUnwrap(ImagePreparation.prepare(photo, hd: true))
        XCTAssertEqual(max(hd.width, hd.height), 3000)
        XCTAssertGreaterThan(hd.jpeg.count, standard.jpeg.count)
        XCTAssertLessThanOrEqual(standard.thumbnail.count, 8 * 1024, "the core refuses a thumbnail over 8 KB")
        XCTAssertLessThanOrEqual(hd.thumbnail.count, 8 * 1024)
    }

    func testASmallPhotoKeepsItsSize() throws {
        let prepared = try XCTUnwrap(ImagePreparation.prepare(try image(width: 640, height: 480), hd: false))
        XCTAssertEqual(prepared.width, 640)
        XCTAssertEqual(prepared.height, 480)
    }

    func testEditsTurnAndCropTheWorkingCopy() throws {
        let photo = try image(width: 400, height: 200)
        var edits = ImageEdits()
        edits.quarterTurns = 1
        let turned = ImageRendering.render(photo, edits)
        XCTAssertEqual([turned.width, turned.height], [200, 400])
        edits.crop = CGRect(x: 0, y: 0.5, width: 1, height: 0.5)
        let cropped = ImageRendering.render(photo, edits)
        XCTAssertEqual([cropped.width, cropped.height], [200, 200])
    }

    func testStrokesStayOnTheirSpotWhenTheCropChangesOrThePhotoTurns() {
        var edits = ImageEdits()
        edits.strokes = [ImageEdits.Stroke(points: [CGPoint(x: 0.25, y: 0.5)], pen: 0)]
        let cropped = EditGeometry.recropped(edits, to: CGRect(x: 0, y: 0, width: 0.5, height: 1))
        XCTAssertEqual(cropped.strokes[0].points[0].x, 0.5, accuracy: 0.0001, "a quarter of the whole is half of its left half")
        let turned = EditGeometry.rotated(edits)
        XCTAssertEqual(turned.quarterTurns, 1)
        XCTAssertEqual(turned.strokes[0].points[0].x, 0.5, accuracy: 0.0001)
        XCTAssertEqual(turned.strokes[0].points[0].y, 0.25, accuracy: 0.0001)
        let back = (0..<3).reduce(turned) { edits, _ in EditGeometry.rotated(edits) }
        XCTAssertEqual(back.quarterTurns, 0)
        XCTAssertEqual(back.strokes[0].points[0].x, 0.25, accuracy: 0.0001, "four turns come back")
    }

    func testTheWaveformHoldsTheLoudestOfEachStretchIn64PointsAtMost() {
        let levels = (0..<640).map { Float($0 % 10) / 9 }
        let points = Waveform.sample(levels)
        XCTAssertEqual(points.count, 64)
        XCTAssertTrue(points.allSatisfy { $0 == 255 }, "every stretch of ten holds a full level")
        XCTAssertEqual(Waveform.sample([0.5, 1]).map { $0 }, [128, 255], "a short recording keeps one point per level")
        XCTAssertEqual(Waveform.level(decibels: 0), 1)
        XCTAssertEqual(Waveform.level(decibels: -80), 0)
        XCTAssertEqual(Waveform.level(decibels: -25), 0.5, accuracy: 0.001)
    }

    func testItemsGoTogetherUnderOneCaptionAndApartUnderSeveral() throws {
        let folder = FileManager.default.temporaryDirectory
        var items = (0..<3).map { MediaItem(kind: .image, file: folder.appendingPathComponent("\($0).jpg"), name: "\($0).jpg", type: .jpeg) }
        XCTAssertEqual(AttachmentDrafting.group(items).count, 1)
        items[1].caption = "the bridge"
        XCTAssertEqual(AttachmentDrafting.group(items).count, 1, "one caption leads the album")
        items[2].caption = "the river"
        XCTAssertEqual(AttachmentDrafting.group(items).map(\.count), [1, 1, 1], "each caption keeps its own photo")
    }

    @MainActor
    func testAFileCopiedInTheFinderPastesAsAnAttachment() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("Agenda \(UUID().uuidString.prefix(4)).pdf")
        try Data(repeating: 7, count: 2_000).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        let board = NSPasteboard(name: NSPasteboard.Name("paste-test-\(UUID().uuidString)"))
        defer { board.releaseGlobally() }
        board.clearContents()
        board.writeObjects([file as NSURL])
        let items = PastingTextView.items(from: board)
        XCTAssertEqual(items.count, 1, "the copied file is not offered")
        XCTAssertEqual(items.first?.name, file.lastPathComponent)
    }

    func testAFileOrPollInAMessageStaysReachableUnderVoiceOver() {
        var message = ChatMessage.fixture(1, text: "Slides")
        XCTAssertFalse(MessageSpeech.keepsParts(message), "a text alone reads as one element")
        message.attachments = [AttachmentView(id: "a", kind: .file, mime: "application/pdf", name: "Slides.pdf", size: 2_000, width: nil, height: nil, durationMs: nil, waveform: Data(), state: .ready, done: 1, total: 1)]
        XCTAssertTrue(MessageSpeech.keepsParts(message), "the file row stays reachable to open it")
    }

    /// A recorded file stands in for the microphone: it stays as the room's draft, comes back in a
    /// new session with its length, goes once sent, and a draft past 30 days is dropped.
    @MainActor
    func testAVoiceDraftStaysOnDiskUntilSentAndOldOnesGo() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("drafts-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let recorded = FileManager.default.temporaryDirectory.appendingPathComponent("take-\(UUID().uuidString).m4a")
        try Data(repeating: 1, count: 4_000).write(to: recorded)
        VoiceDrafts(folder: folder).save("room-a", file: recorded, duration: .seconds(11), levels: [0.2, 0.8])
        let reopened = VoiceDrafts(folder: folder)
        XCTAssertEqual(reopened.durations["room-a"], .seconds(11), "the draft did not come back with its length")
        let draft = try XCTUnwrap(reopened.draft("room-a"))
        XCTAssertEqual(draft.levels, [0.2, 0.8])
        XCTAssertEqual(RoomListPreview.of(.fixture(), voiceDraft: draft.duration).text, "Voice message 0:11")
        reopened.remove("room-a")
        XCTAssertNil(VoiceDrafts(folder: folder).draft("room-a"), "a sent draft stays")

        let old = FileManager.default.temporaryDirectory.appendingPathComponent("old-\(UUID().uuidString).m4a")
        try Data([1]).write(to: old)
        VoiceDrafts(folder: folder).save("room-b", file: old, duration: .seconds(3), levels: [])
        let info = folder.appendingPathComponent("room-b.json")
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -31 * 24 * 3600)], ofItemAtPath: info.path)
        XCTAssertNil(VoiceDrafts(folder: folder).draft("room-b"), "a draft past 30 days stays")
    }
}
