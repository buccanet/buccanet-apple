import SwiftUI

/// A photo in the preview, with its edits shown as they will be sent. Crop shows the whole turned
/// photo with the crop's frame to drag, Rotate turns it a quarter clockwise, and Draw adds strokes
/// in a pen colour, with Undo for the last one. The original file never changes.
struct ImageEditorStage: View {
    @Environment(\.theme) private var theme
    @Binding var item: MediaItem
    @Binding var mode: MediaPreview.EditMode
    @State private var base: CGImage?
    @State private var turned: CGImage?
    @State private var cropDraft = CGRect(x: 0, y: 0, width: 1, height: 1)
    @State private var pen = 0
    @State private var stroke: ImageEdits.Stroke?

    /// The size a photo is worked on at, the size it is sent at.
    private static let workingSide = ImagePreparation.standardSide

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geometry in
                canvas(in: geometry.size)
            }
            .padding(Space.lg)
            if mode == .crop { cropControls }
            if mode == .draw { drawControls }
        }
        .task(id: item.file) {
            guard let data = try? Data(contentsOf: item.file) else { return }
            base = await MediaCache.decode(data, longestSide: Self.workingSide)
        }
        .task(id: "\(item.edits.quarterTurns)/\(base == nil)") {
            guard let base else { return }
            turned = ImageRendering.rotated(base, quarterTurns: item.edits.quarterTurns)
        }
        .onChange(of: mode) { if mode == .crop { cropDraft = item.edits.crop } }
    }

    @ViewBuilder
    private func canvas(in size: CGSize) -> some View {
        if let turned {
            let shown = mode == .crop ? CGRect(x: 0, y: 0, width: 1, height: 1) : item.edits.crop
            let aspect = CGFloat(turned.width) * shown.width / max(1, CGFloat(turned.height) * shown.height)
            let frame = Self.fitted(aspect: aspect, in: size)
            ZStack(alignment: .topLeading) {
                CroppedImage(image: turned, crop: shown)
                    .frame(width: frame.width, height: frame.height)
                    .offset(x: frame.minX, y: frame.minY)
                if mode == .crop {
                    CropOverlay(crop: $cropDraft, bounds: frame)
                } else {
                    StrokesLayer(strokes: item.edits.strokes + (stroke.map { [$0] } ?? []))
                        .frame(width: frame.width, height: frame.height)
                        .offset(x: frame.minX, y: frame.minY)
                        .allowsHitTesting(false)
                }
            }
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .contentShape(Rectangle())
            .gesture(mode == .draw ? drawing(in: frame) : nil)
        } else {
            ProgressView().tint(.white).frame(width: size.width, height: size.height)
        }
    }

    /// The largest rectangle of an aspect ratio that fits, centred.
    static func fitted(aspect: CGFloat, in size: CGSize) -> CGRect {
        guard aspect > 0, size.width > 0, size.height > 0 else { return .zero }
        let width = min(size.width, size.height * aspect)
        let height = width / aspect
        return CGRect(x: (size.width - width) / 2, y: (size.height - height) / 2, width: width, height: height)
    }

    private func drawing(in frame: CGRect) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let point = CGPoint(x: (value.location.x - frame.minX) / frame.width, y: (value.location.y - frame.minY) / frame.height)
                if stroke == nil { stroke = ImageEdits.Stroke(points: [], pen: pen) }
                stroke?.points.append(point)
            }
            .onEnded { _ in
                if let stroke { item.edits.strokes.append(stroke) }
                stroke = nil
            }
    }

    private var cropControls: some View {
        EditorControls {
            EditorTextButton(title: "Cancel") { mode = .view }
            Spacer()
            ViewerButton(symbol: "rotate.right", label: "Rotate") { rotate() }.accessibilityIdentifier("preview-rotate")
            ViewerButton(symbol: "arrow.counterclockwise", label: "Reset") { cropDraft = CGRect(x: 0, y: 0, width: 1, height: 1) }
            Spacer()
            EditorTextButton(title: "Done") {
                item.edits = EditGeometry.recropped(item.edits, to: cropDraft)
                mode = .view
            }
            .accessibilityIdentifier("preview-crop-done")
        }
    }

    private var drawControls: some View {
        EditorControls {
            ViewerButton(symbol: "arrow.uturn.backward", label: "Undo") { _ = item.edits.strokes.popLast() }
                .disabled(item.edits.strokes.isEmpty)
                .accessibilityIdentifier("preview-undo")
            Spacer()
            ForEach(Swatches.pens.indices, id: \.self) { index in
                Button { pen = index } label: {
                    Circle().fill(Swatches.pens[index])
                        .frame(width: Space.xl, height: Space.xl)
                        .overlay(Circle().strokeBorder(.white, lineWidth: pen == index ? 3 : 1))
                        .frame(width: Space.xl + Space.sm, height: Size.touch)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: "Pen \(index + 1)"))
            }
            Spacer()
            EditorTextButton(title: "Done") { mode = .view }.accessibilityIdentifier("preview-draw-done")
        }
    }

    /// A quarter turn clockwise carries the crop and the strokes along with the photo.
    private func rotate() {
        item.edits = EditGeometry.rotated(EditGeometry.recropped(item.edits, to: cropDraft))
        cropDraft = item.edits.crop
    }
}

/// The part of a picture inside a unit crop, filling its frame.
private struct CroppedImage: View {
    let image: CGImage
    let crop: CGRect

    var body: some View {
        GeometryReader { geometry in
            Image(decorative: image, scale: 1)
                .resizable()
                .frame(width: geometry.size.width / crop.width, height: geometry.size.height / crop.height)
                .offset(x: -crop.minX * geometry.size.width / crop.width, y: -crop.minY * geometry.size.height / crop.height)
        }
        .clipped()
    }
}

/// The strokes drawn on a photo, in unit coordinates of its frame.
struct StrokesLayer: View {
    let strokes: [ImageEdits.Stroke]

    var body: some View {
        Canvas { context, size in
            for stroke in strokes where !stroke.points.isEmpty {
                var path = Path()
                path.addLines(stroke.points.map { CGPoint(x: $0.x * size.width, y: $0.y * size.height) })
                let width = stroke.width * min(size.width, size.height)
                let color = Swatches.pens[min(max(stroke.pen, 0), Swatches.pens.count - 1)]
                context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            }
        }
    }
}

private struct EditorControls<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: Space.sm) { content }
            .padding(.horizontal, Space.lg)
            .padding(.vertical, Space.md)
    }
}

private struct EditorTextButton: View {
    @Environment(\.theme) private var theme
    let title: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).font(theme.level(.body, .semibold)).foregroundStyle(.white).lineLimit(1).fixedSize().frame(minHeight: Size.touch)
        }
        .buttonStyle(.plain)
    }
}
