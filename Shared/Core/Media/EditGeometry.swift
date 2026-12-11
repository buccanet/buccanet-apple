import CoreGraphics

/// Keeps a photo's strokes where they were drawn when its crop changes or it turns: strokes live in
/// the cropped picture's unit space, so each change moves them through the whole picture's space.
enum EditGeometry {
    /// The same edits with another crop, the strokes staying on the same spot of the picture.
    static func recropped(_ edits: ImageEdits, to crop: CGRect) -> ImageEdits {
        var out = edits
        out.crop = crop.standardized
        out.strokes = edits.strokes.map { stroke in
            var moved = stroke
            moved.points = stroke.points.map { into(crop: out.crop, whole(of: $0, in: edits.crop)) }
            return moved
        }
        return out
    }

    /// The edits after a quarter turn clockwise: the crop and the strokes turn with the picture.
    static func rotated(_ edits: ImageEdits) -> ImageEdits {
        let crop = edits.crop
        var out = edits
        out.quarterTurns = (edits.quarterTurns + 1) % 4
        out.crop = CGRect(x: 1 - crop.maxY, y: crop.minX, width: crop.height, height: crop.width)
        out.strokes = edits.strokes.map { stroke in
            var moved = stroke
            moved.points = stroke.points.map { point in
                let spot = whole(of: point, in: crop)
                return into(crop: out.crop, CGPoint(x: 1 - spot.y, y: spot.x))
            }
            return moved
        }
        return out
    }

    private static func whole(of point: CGPoint, in crop: CGRect) -> CGPoint {
        CGPoint(x: crop.minX + point.x * crop.width, y: crop.minY + point.y * crop.height)
    }

    private static func into(crop: CGRect, _ point: CGPoint) -> CGPoint {
        CGPoint(x: (point.x - crop.minX) / max(crop.width, 0.0001), y: (point.y - crop.minY) / max(crop.height, 0.0001))
    }
}
