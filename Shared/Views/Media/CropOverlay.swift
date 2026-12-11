import SwiftUI

/// The crop's frame over the whole photo: the part left out dims, each corner follows the finger,
/// and dragging inside moves the frame. The frame never leaves the photo or shrinks below a tenth
/// of it.
struct CropOverlay: View {
    @Binding var crop: CGRect
    /// Where the whole photo stands on screen.
    let bounds: CGRect
    @State private var start: CGRect?

    private static let smallest: CGFloat = 0.1
    private static let handle: CGFloat = Size.touch

    private enum Corner: CaseIterable {
        case topLeading, topTrailing, bottomLeading, bottomTrailing
    }

    var body: some View {
        let rect = onScreen(crop)
        ZStack(alignment: .topLeading) {
            Path { path in
                path.addRect(bounds)
                path.addRect(rect)
            }
            .fill(Color.black.opacity(0.55), style: FillStyle(eoFill: true))
            Rectangle()
                .strokeBorder(.white, lineWidth: 2)
                .frame(width: rect.width, height: rect.height)
                .offset(x: rect.minX, y: rect.minY)
                .contentShape(Rectangle())
                .gesture(move)
            ForEach(Corner.allCases, id: \.self) { corner in
                let point = position(of: corner, in: rect)
                Circle()
                    .fill(.white)
                    .frame(width: Space.lg, height: Space.lg)
                    .frame(width: Self.handle, height: Self.handle)
                    .contentShape(Rectangle())
                    .offset(x: point.x - Self.handle / 2, y: point.y - Self.handle / 2)
                    .gesture(resize(corner))
                    .accessibilityElement()
                    .accessibilityLabel("Crop corner")
                    .accessibilityIdentifier("crop-corner-\(corner)")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("crop-frame")
    }

    private func onScreen(_ unit: CGRect) -> CGRect {
        CGRect(
            x: bounds.minX + unit.minX * bounds.width, y: bounds.minY + unit.minY * bounds.height,
            width: unit.width * bounds.width, height: unit.height * bounds.height
        )
    }

    private func position(of corner: Corner, in rect: CGRect) -> CGPoint {
        switch corner {
        case .topLeading: CGPoint(x: rect.minX, y: rect.minY)
        case .topTrailing: CGPoint(x: rect.maxX, y: rect.minY)
        case .bottomLeading: CGPoint(x: rect.minX, y: rect.maxY)
        case .bottomTrailing: CGPoint(x: rect.maxX, y: rect.maxY)
        }
    }

    private func unit(_ translation: CGSize) -> CGSize {
        CGSize(width: translation.width / max(bounds.width, 1), height: translation.height / max(bounds.height, 1))
    }

    private var move: some Gesture {
        DragGesture()
            .onChanged { value in
                let from = start ?? crop
                start = from
                let shift = unit(value.translation)
                crop.origin = CGPoint(
                    x: min(max(0, from.minX + shift.width), 1 - from.width),
                    y: min(max(0, from.minY + shift.height), 1 - from.height)
                )
            }
            .onEnded { _ in start = nil }
    }

    private func resize(_ corner: Corner) -> some Gesture {
        DragGesture()
            .onChanged { value in
                let from = start ?? crop
                start = from
                crop = Self.resized(from, corner: corner, by: unit(value.translation))
            }
            .onEnded { _ in start = nil }
    }

    private static func resized(_ rect: CGRect, corner: Corner, by shift: CGSize) -> CGRect {
        var (left, top, right, bottom) = (rect.minX, rect.minY, rect.maxX, rect.maxY)
        switch corner {
        case .topLeading: (left, top) = (left + shift.width, top + shift.height)
        case .topTrailing: (right, top) = (right + shift.width, top + shift.height)
        case .bottomLeading: (left, bottom) = (left + shift.width, bottom + shift.height)
        case .bottomTrailing: (right, bottom) = (right + shift.width, bottom + shift.height)
        }
        left = min(max(0, left), right - smallest)
        top = min(max(0, top), bottom - smallest)
        right = max(min(1, right), left + smallest)
        bottom = max(min(1, bottom), top + smallest)
        return CGRect(x: left, y: top, width: right - left, height: bottom - top)
    }
}
