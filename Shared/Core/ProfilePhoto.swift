import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Turns a picked image into the photo the core takes: the centre square, 256 pixels a side, as a
/// JPEG under 64 KB. The quality steps down from 0.85 until the file fits.
enum ProfilePhoto {
    static let side = 256
    static let maxBytes = 64_000
    static let qualities: [CGFloat] = [0.85, 0.75, 0.65, 0.55, 0.45, 0.35, 0.25]

    enum Failure: Error {
        case unreadable
        case tooLarge
    }

    static func jpeg(from data: Data) throws -> Data {
        guard let image = squareThumbnail(data) else { throw Failure.unreadable }
        for quality in qualities {
            if let encoded = encode(image, quality: quality), encoded.count <= maxBytes { return encoded }
        }
        throw Failure.tooLarge
    }

    /// Decodes the image upright and small enough to crop, then draws its centre square at 256 pixels.
    private static func squareThumbnail(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: side * 4,
        ]
        guard let upright = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let crop = min(upright.width, upright.height)
        let square = CGRect(x: (upright.width - crop) / 2, y: (upright.height - crop) / 2, width: crop, height: crop)
        guard let cropped = upright.cropping(to: square) else { return nil }
        return draw(cropped)
    }

    private static func draw(_ image: CGImage) -> CGImage? {
        let context = CGContext(
            data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        )
        context?.interpolationQuality = .high
        context?.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
        return context?.makeImage()
    }

    private static func encode(_ image: CGImage, quality: CGFloat) -> Data? {
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        return CGImageDestinationFinalize(destination) ? output as Data : nil
    }
}
