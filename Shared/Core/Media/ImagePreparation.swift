import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Turns a picked image into what the core sends: a JPEG whose longest side is 1600 pixels (3000
/// in HD) at about 80% quality, its size, and a thumbnail of 8 KB at most that the bubble shows
/// before the bytes arrive. Runs off the main actor; nothing here touches the interface.
enum ImagePreparation {
    /// The longest side of a sent image, and of one sent in HD.
    static let standardSide = 1600
    static let hdSide = 3000
    static let quality = 0.8
    /// The core refuses a thumbnail over 8 KB.
    static let thumbnailLimit = 8 * 1024

    struct Prepared {
        let jpeg: Data
        let width: Int
        let height: Int
        let thumbnail: Data
    }

    /// Prepares an image already decoded and edited, such as one cropped or drawn on.
    static func prepare(_ image: CGImage, hd: Bool) -> Prepared? {
        let side = hd ? hdSide : standardSide
        let scaled = scaled(image, longestSide: side)
        guard let jpeg = jpeg(scaled, quality: quality), let thumbnail = thumbnail(of: scaled) else { return nil }
        return Prepared(jpeg: jpeg, width: scaled.width, height: scaled.height, thumbnail: thumbnail)
    }

    /// Decodes picked bytes at the size it will be sent, upright as the camera held it, without
    /// decoding the whole original first.
    static func decode(_ data: Data, longestSide: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: longestSide,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    /// The thumbnail the core carries in the message: halved in size and quality until it fits 8 KB.
    static func thumbnail(of image: CGImage) -> Data? {
        var side = 96
        var quality = 0.6
        while side >= 16 {
            let small = scaled(image, longestSide: side)
            if let data = jpeg(small, quality: quality), data.count <= thumbnailLimit { return data }
            if quality > 0.3 { quality -= 0.15 } else { side /= 2 }
        }
        return nil
    }

    static func jpeg(_ image: CGImage, quality: Double) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }

    /// The image with its longest side at most `longestSide`; a smaller one stays as it is.
    static func scaled(_ image: CGImage, longestSide: Int) -> CGImage {
        let longest = max(image.width, image.height)
        guard longest > longestSide else { return image }
        let factor = Double(longestSide) / Double(longest)
        let width = max(1, Int((Double(image.width) * factor).rounded()))
        let height = max(1, Int((Double(image.height) * factor).rounded()))
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else { return image }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage() ?? image
    }
}
