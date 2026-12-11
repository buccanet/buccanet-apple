import SwiftUI

/// The preview of a message's first link: the page's picture, its title and its site. In a bubble
/// a tap opens the page; above the composer a close button takes the preview away and keeps the link.
struct LinkPreviewCard: View {
    @Environment(\.theme) private var theme
    @Environment(\.openURL) private var openURL
    let preview: LinkPreview
    let ink: Color
    var remove: (() -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: Space.sm) {
            if let picture = Self.decode(preview.thumbnail) {
                Image(decorative: picture, scale: 1)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.tail))
            }
            VStack(alignment: .leading, spacing: Space.xs / 2) {
                if let title = preview.title {
                    Text(verbatim: title).font(theme.level(.secondary, .semibold)).foregroundStyle(ink).lineLimit(2)
                }
                Text(verbatim: preview.description ?? URL(string: preview.url)?.host() ?? preview.url)
                    .font(theme.level(.small))
                    .foregroundStyle(ink.opacity(0.75))
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if let remove {
                Button(action: remove) {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(theme.palette.muted).frame(width: Size.touch, height: Size.touch)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Remove the preview")
                .accessibilityIdentifier("link-preview-remove")
            }
        }
        .padding(Space.sm)
        .background(ink.opacity(0.08), in: RoundedRectangle(cornerRadius: theme.terminal ? Radius.terminal : Radius.tail))
        .contentShape(Rectangle())
        .onTapGesture { if remove == nil, let url = URL(string: preview.url) { openURL(url) } }
        .accessibilityIdentifier("link-preview")
    }

    private static func decode(_ data: Data) -> CGImage? {
        guard !data.isEmpty, let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}
