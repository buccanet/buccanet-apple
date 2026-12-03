import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import BuccanetMac

/// The rules a face follows on every platform: an agent's mark from its device id, and the photo
/// the core accepts.
final class FaceTests: XCTestCase {
    /// The vectors Android's AgentMarksTest.kt checks: the sum of the id's UTF-8 bytes, modulo 8.
    func testAgentMarkMatchesTheSharedVectors() {
        let vectors: [(id: String, sum: Int, index: Int, symbol: String)] = [
            ("agent-a", 669, 5, "wand.and.stars"),
            ("0fd3bf45-00f6-4613-9d07-990105e760ba", 2269, 5, "wand.and.stars"),
            ("", 0, 0, "sparkles"),
            ("claude", 622, 6, "paperplane"),
            ("é", 364, 4, "cube"),
        ]
        for vector in vectors {
            XCTAssertEqual(vector.id.utf8.reduce(0) { $0 + Int($1) }, vector.sum, vector.id)
            let identity = AgentIdentity(deviceId: vector.id)
            XCTAssertEqual(identity.index, vector.index, vector.id)
            XCTAssertEqual(identity.symbol, vector.symbol, vector.id)
        }
    }

    /// A wide photo becomes its centre square at 256 pixels, as a JPEG under 64 KB.
    func testPhotoIsASmallSquareJpeg() throws {
        let jpeg = try ProfilePhoto.jpeg(from: noise(width: 1600, height: 900))
        XCTAssertLessThanOrEqual(jpeg.count, ProfilePhoto.maxBytes)
        let source = try XCTUnwrap(CGImageSourceCreateWithData(jpeg as CFData, nil))
        XCTAssertEqual(CGImageSourceGetType(source) as String?, UTType.jpeg.identifier)
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        XCTAssertEqual(image.width, 256)
        XCTAssertEqual(image.height, 256)
    }

    func testUnreadableBytesAreRefused() {
        XCTAssertThrowsError(try ProfilePhoto.jpeg(from: Data("not an image".utf8)))
    }

    /// Random pixels compress poorly, so the quality has to step down to fit.
    private func noise(width: Int, height: Int) throws -> Data {
        var bytes = (0..<(width * height * 4)).map { _ in UInt8.random(in: 0...255) }
        let context = try XCTUnwrap(CGContext(
            data: &bytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        let image = try XCTUnwrap(context.makeImage())
        let output = NSMutableData()
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(output, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return output as Data
    }
}
