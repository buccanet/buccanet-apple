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
}
