import AVKit
import SwiftUI

/// One photo or video of the viewer. A photo shows the picture the bubble already had, then the
/// full image; a video plays in the system player, which handles buffering, seeking, volume and
/// full screen.
struct ViewerPage: View {
    @Environment(Session.self) private var session
    let item: ViewerItem
    @Binding var zoomed: Bool
    @State private var image: CGImage?
    @State private var player: AVPlayer?

    var body: some View {
        Group {
            if item.attachment.kind == .video {
                if let player {
                    VideoPlayer(player: player).onDisappear { player.pause() }
                } else {
                    placeholder
                }
            } else if let image {
                ZoomableImage(image: image, zoomed: $zoomed)
            } else {
                placeholder
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: "\(item.attachment.id)/\(item.attachment.state)") { await load() }
    }

    private var placeholder: some View {
        ProgressView().tint(.white).frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// The bubble's decoded picture first, then the whole image or the video's file.
    private func load() async {
        let id = item.attachment.id
        image = MediaCache.shared.image("\(id)/full") ?? MediaCache.shared.image(id)
        guard let bytes = await session.media(id) else { return }
        if item.attachment.kind == .video {
            guard let file = try? MediaCache.file(for: item.attachment, bytes: bytes) else { return }
            player = AVPlayer(url: file)
        } else if let decoded = await MediaCache.decode(bytes, longestSide: 4096) {
            image = decoded
        }
    }
}

/// A picture that zooms around the fingers' focal point, or where a double tap lands, and pans
/// once zoomed. At its normal size it leaves horizontal swipes to the pages and vertical ones to
/// closing.
struct ZoomableImage: View {
    let image: CGImage
    @Binding var zoomed: Bool
    @State private var scale: CGFloat = 1
    @State private var settledScale: CGFloat = 1
    @State private var anchor: UnitPoint = .center
    @State private var offset: CGSize = .zero
    @State private var settledOffset: CGSize = .zero

    private static let maxScale: CGFloat = 5
    private static let doubleTapScale: CGFloat = 2.5

    var body: some View {
        GeometryReader { geometry in
            Image(decorative: image, scale: 1)
                .resizable()
                .scaledToFit()
                .scaleEffect(scale, anchor: anchor)
                .offset(offset)
                .frame(width: geometry.size.width, height: geometry.size.height)
                .contentShape(Rectangle())
                .gesture(pinch)
                .simultaneousGesture(scale > 1 ? pan : nil)
                .gesture(SpatialTapGesture(count: 2).onEnded { tap in doubleTap(at: tap.location, in: geometry.size) })
        }
        .onChange(of: scale) { zoomed = scale > 1.01 }
        .accessibilityElement()
        .accessibilityLabel("Photo")
        .accessibilityAddTraits(.isImage)
    }

    private var pinch: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                if settledScale == 1 { anchor = value.startAnchor }
                scale = min(Self.maxScale, max(1, settledScale * value.magnification))
            }
            .onEnded { _ in
                settledScale = scale
                if scale <= 1.01 { reset() }
            }
    }

    private var pan: some Gesture {
        DragGesture()
            .onChanged { value in
                offset = CGSize(width: settledOffset.width + value.translation.width, height: settledOffset.height + value.translation.height)
            }
            .onEnded { _ in settledOffset = offset }
    }

    private func doubleTap(at point: CGPoint, in size: CGSize) {
        withAnimation(Motion.context) {
            if scale > 1.01 {
                reset()
            } else {
                anchor = UnitPoint(x: point.x / max(size.width, 1), y: point.y / max(size.height, 1))
                scale = Self.doubleTapScale
                settledScale = scale
            }
        }
    }

    private func reset() {
        scale = 1
        settledScale = 1
        offset = .zero
        settledOffset = .zero
        anchor = .center
    }
}
