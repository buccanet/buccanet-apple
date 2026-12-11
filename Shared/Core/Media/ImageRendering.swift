import CoreGraphics
import Foundation
import SwiftUI

/// Applies an image's edits to a working copy: quarter turns first, then the crop, then the
/// strokes, so what leaves is exactly what the preview showed.
enum ImageRendering {
    static func render(_ image: CGImage, _ edits: ImageEdits) -> CGImage {
        guard !edits.isEmpty else { return image }
        let turned = rotated(image, quarterTurns: edits.quarterTurns)
        let cropped = crop(turned, to: edits.crop)
        return draw(edits.strokes, on: cropped)
    }

    static func rotated(_ image: CGImage, quarterTurns: Int) -> CGImage {
        let turns = ((quarterTurns % 4) + 4) % 4
        guard turns != 0 else { return image }
        let swap = turns % 2 == 1
        let (width, height) = swap ? (image.height, image.width) : (image.width, image.height)
        guard let context = canvas(width: width, height: height) else { return image }
        context.translateBy(x: CGFloat(width) / 2, y: CGFloat(height) / 2)
        // Core Graphics turns counterclockwise for positive angles, with y up.
        context.rotate(by: -CGFloat(turns) * .pi / 2)
        context.draw(image, in: CGRect(x: -CGFloat(image.width) / 2, y: -CGFloat(image.height) / 2, width: CGFloat(image.width), height: CGFloat(image.height)))
        return context.makeImage() ?? image
    }

    /// The part of the image inside a unit rectangle whose origin is the top left corner.
    static func crop(_ image: CGImage, to unit: CGRect) -> CGImage {
        let full = CGRect(x: 0, y: 0, width: 1, height: 1)
        let clamped = unit.intersection(full)
        guard clamped != full, !clamped.isEmpty else { return image }
        let pixels = CGRect(
            x: clamped.minX * CGFloat(image.width), y: clamped.minY * CGFloat(image.height),
            width: clamped.width * CGFloat(image.width), height: clamped.height * CGFloat(image.height)
        ).integral
        return image.cropping(to: pixels) ?? image
    }

    static func draw(_ strokes: [ImageEdits.Stroke], on image: CGImage, pens: [CGColor] = penColors) -> CGImage {
        guard !strokes.isEmpty, let context = canvas(width: image.width, height: image.height) else { return image }
        let size = CGSize(width: image.width, height: image.height)
        context.draw(image, in: CGRect(origin: .zero, size: size))
        // Strokes are kept with y down, as the preview draws them.
        context.translateBy(x: 0, y: size.height)
        context.scaleBy(x: 1, y: -1)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        for stroke in strokes where stroke.points.count > 0 {
            context.setStrokeColor(pens[min(max(stroke.pen, 0), pens.count - 1)])
            context.setLineWidth(stroke.width * min(size.width, size.height))
            let points = stroke.points.map { CGPoint(x: $0.x * size.width, y: $0.y * size.height) }
            context.move(to: points[0])
            for point in points.dropFirst() { context.addLine(to: point) }
            if points.count == 1 { context.addLine(to: points[0]) }
            context.strokePath()
        }
        return context.makeImage() ?? image
    }

    /// The pens as Core Graphics colours, from the one place colours are written.
    static var penColors: [CGColor] {
        Swatches.pens.map { $0.resolve(in: EnvironmentValues()).cgColor }
    }

    private static func canvas(width: Int, height: Int) -> CGContext? {
        CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
    }
}
