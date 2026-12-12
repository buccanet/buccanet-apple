import AVFoundation
import SwiftUI

/// The items of a preview in their order, each numbered: a tap shows one, its cross removes it and
/// the numbers that follow move up, and the last square adds more from the library.
struct PreviewStrip: View {
    @Environment(\.theme) private var theme
    @Binding var items: [MediaItem]
    @Binding var selected: UUID?
    let addMore: () -> Void

    private static let side: CGFloat = 56

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Space.sm) {
                ForEach(Array(items.enumerated()), id: \.element.id) { offset, item in
                    cell(item, number: offset + 1)
                }
                Button(action: addMore) {
                    Image(systemName: "plus")
                        .font(theme.level(.heading))
                        .foregroundStyle(.white)
                        .frame(width: Self.side, height: Self.side)
                        .background(.white.opacity(0.15), in: RoundedRectangle(cornerRadius: Radius.tail))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add more")
                .accessibilityIdentifier("preview-add")
            }
            .padding(.vertical, Space.xs)
        }
    }

    private func cell(_ item: MediaItem, number: Int) -> some View {
        let chosen = item.id == selected
        return Button { selected = item.id } label: {
            StripThumbnail(item: item)
                .frame(width: Self.side, height: Self.side)
                .clipShape(RoundedRectangle(cornerRadius: Radius.tail))
                .overlay(RoundedRectangle(cornerRadius: Radius.tail).strokeBorder(chosen ? theme.palette.action : .clear, lineWidth: 2))
                .overlay(alignment: .topLeading) {
                    Text(verbatim: "\(number)")
                        .font(theme.level(.small, .bold).monospacedDigit())
                        .foregroundStyle(theme.palette.onAction)
                        .frame(minWidth: 18, minHeight: 18)
                        .background(theme.palette.action, in: Circle())
                        .padding(Space.xs / 2)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(String(localized: "Item \(number) of \(items.count)"))
        .accessibilityAddTraits(chosen ? .isSelected : [])
        .overlay(alignment: .topTrailing) {
            if chosen && items.count > 1 {
                Button { remove(item) } label: {
                    Image(systemName: "xmark.circle.fill").font(theme.level(.body)).foregroundStyle(.white, .black.opacity(0.6))
                        .frame(width: Size.touch, height: Size.touch)
                        .contentShape(Rectangle())
                }
                .padding(-(Size.touch - 24) / 2)
                .buttonStyle(.plain)
                .offset(x: Space.xs, y: -Space.xs)
                .accessibilityLabel("Remove")
                .accessibilityIdentifier("preview-remove")
            }
        }
    }

    private func remove(_ item: MediaItem) {
        guard let index = items.firstIndex(of: item) else { return }
        items.remove(at: index)
        selected = items[min(index, items.count - 1)].id
    }
}

/// A small picture of a picked item, decoded at the strip's size.
private struct StripThumbnail: View {
    @Environment(\.theme) private var theme
    let item: MediaItem
    @State private var image: CGImage?

    var body: some View {
        ZStack {
            Color.white.opacity(0.15)
            if let image {
                Image(decorative: image, scale: 1).resizable().scaledToFill()
            } else if item.kind == .file {
                Image(systemName: "doc").foregroundStyle(.white)
            }
            if item.kind == .video {
                Image(systemName: "video.fill").font(theme.level(.small)).foregroundStyle(.white).shadow(radius: 2)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing).padding(Space.xs)
            }
        }
        .task(id: item.file) { image = await Self.thumbnail(item) }
    }

    private static func thumbnail(_ item: MediaItem) async -> CGImage? {
        switch item.kind {
        case .image:
            guard let data = try? Data(contentsOf: item.file) else { return nil }
            return await MediaCache.decode(data, longestSide: 160)
        case .video:
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: item.file))
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: 160, height: 160)
            return try? await generator.image(at: .zero).image
        case .file:
            return nil
        }
    }
}
