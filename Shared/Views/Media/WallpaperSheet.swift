import SwiftUI

/// A room's wallpaper and the colour of the person's own bubbles, on this device alone. A preview
/// shows a short exchange, a day and the ticks on the choice before it is kept; Cancel keeps the
/// room as it was.
struct WallpaperSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    let roomId: String
    @State private var look: RoomLook = .plain

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.lg) {
                    WallpaperPreview(look: look)
                        .frame(height: 220)
                        .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                        .environment(\.roomLook, look)
                    SectionTitle("Wallpaper")
                    swatchRow(Swatches.wallpapers.map { ($0.id, String(localized: $0.name)) }, selected: look.wallpaper) { look.wallpaper = $0 } swatch: { id in
                        let wallpaper = Swatches.wallpapers.first { $0.id == id }
                        LinearGradient(colors: [wallpaper?.top ?? .clear, wallpaper?.bottom ?? .clear], startPoint: .top, endPoint: .bottom)
                    }
                    SectionTitle("Your bubbles")
                    swatchRow(Swatches.bubbles.map { ($0.id, String(localized: $0.name)) }, selected: look.bubble) { look.bubble = $0 } swatch: { id in
                        Swatches.bubbles.first { $0.id == id }?.fill ?? .clear
                    }
                }
                .padding(Space.lg)
            }
            .background(theme.palette.ground)
            .navigationTitle("Wallpaper and colour")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        RoomLooks.shared.set(look, for: roomId)
                        dismiss()
                    }
                    .accessibilityIdentifier("wallpaper-done")
                }
            }
        }
        .onAppear { look = RoomLooks.shared.look(roomId) }
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 560)
        #endif
    }

    /// A row of round swatches led by the room's default, the chosen one ringed.
    private func swatchRow<Fill: View>(
        _ ids: [(id: String, name: String)], selected: String?, choose: @escaping (String?) -> Void, @ViewBuilder swatch: @escaping (String) -> Fill
    ) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Space.md) {
                SwatchButton(selected: selected == nil, label: String(localized: "Default"), id: "default") { choose(nil) } fill: {
                    theme.palette.ground.overlay(Image(systemName: "nosign").foregroundStyle(theme.palette.muted))
                }
                ForEach(ids, id: \.id) { entry in
                    SwatchButton(selected: selected == entry.id, label: entry.name, id: entry.id) { choose(entry.id) } fill: { swatch(entry.id) }
                }
            }
            .padding(Space.xs)
        }
    }
}

private struct SwatchButton<Fill: View>: View {
    @Environment(\.theme) private var theme
    let selected: Bool
    let label: String
    let id: String
    let action: () -> Void
    @ViewBuilder let fill: Fill

    var body: some View {
        Button(action: action) {
            fill
                .frame(width: Size.touch, height: Size.touch)
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(theme.palette.separator, lineWidth: 1))
                .padding(Space.xs)
                .overlay(Circle().strokeBorder(selected ? theme.palette.tint : .clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("swatch-\(id)")
    }
}

/// A short exchange on the chosen wallpaper: a day, someone else's bubble, and two of the
/// person's own with their ticks, delivered and read.
private struct WallpaperPreview: View {
    @Environment(\.theme) private var theme
    let look: RoomLook

    var body: some View {
        let palette = theme.palette
        VStack(spacing: Space.sm) {
            Text("Today")
                .font(theme.level(.meta, .semibold))
                .foregroundStyle(palette.muted)
                .padding(.horizontal, Space.md)
                .padding(.vertical, Space.xs)
                .background(look.wallpaperSwatch == nil ? palette.quietFill : palette.ground.opacity(0.92), in: Capsule())
            sample(String(localized: "Are we still on for Friday?"), own: false, delivery: nil)
            sample(String(localized: "Yes, see you at eight."), own: true, delivery: .delivered)
            sample(String(localized: "I'll bring the map."), own: true, delivery: .read)
        }
        .padding(Space.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(RoomBackdrop(look: look))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Preview")
    }

    private func sample(_ text: String, own: Bool, delivery: Delivery?) -> some View {
        let palette = theme.palette
        return HStack {
            if own { Spacer(minLength: Space.xxl) }
            HStack(alignment: .lastTextBaseline, spacing: Space.sm) {
                Text(text).font(theme.level(.body)).foregroundStyle(own ? look.ownInk(palette) : palette.ink)
                HStack(spacing: Space.xs) {
                    Text(MessageTime.clock(.now, twentyFour: false)).font(theme.level(.small))
                    if let delivery { DeliveryMark(delivery: delivery) }
                }
                .foregroundStyle(own ? look.ownMeta(palette) : palette.muted)
            }
            .padding(.horizontal, Space.md)
            .padding(.vertical, Space.sm)
            .background(own ? look.ownFill(palette) : palette.theirBubble, in: RoundedRectangle(cornerRadius: Radius.bubble, style: .continuous))
            if !own { Spacer(minLength: Space.xxl) }
        }
    }
}
