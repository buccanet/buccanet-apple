import SwiftUI

/// The round button that takes the person back to the newest message while they read older ones,
/// with the count of messages that came meanwhile. It floats over the conversation's corner,
/// clear of the composer.
struct JumpToLatest: View {
    @Environment(\.theme) private var theme
    let count: Int
    let visible: Bool
    let jump: () -> Void

    var body: some View {
        ZStack {
            if visible { button.transition(.scale(scale: 0.8).combined(with: .opacity)) }
        }
        .animation(Motion.context, value: visible)
        .padding(Space.md)
    }

    private var button: some View {
        let palette = theme.palette
        let shape = RoundedRectangle(cornerRadius: theme.terminal ? Radius.terminal : Size.touch / 2, style: .continuous)
        return Button(action: jump) {
            Image(systemName: "chevron.down")
                .font(theme.level(.body, .semibold))
                .foregroundStyle(palette.ink)
                .frame(width: Size.touch, height: Size.touch)
                .background(palette.row ?? palette.ground, in: shape)
                .overlay { shape.strokeBorder(palette.separator, lineWidth: 1) }
                .overlay(alignment: .topTrailing) { if count > 0 { badge } }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(count > 0 ? String(localized: "Jump to latest, \(count) new messages") : String(localized: "Jump to latest"))
        .accessibilityIdentifier("jump-to-latest")
    }

    private var badge: some View {
        Text(verbatim: count > 99 ? "99+" : "\(count)")
            .font(theme.level(.small, .bold))
            .foregroundStyle(theme.palette.onAction)
            .padding(.horizontal, Space.xs)
            .padding(.vertical, Space.xs / 2)
            .background(theme.palette.action, in: Capsule())
            .offset(x: Space.xs, y: -Space.xs)
            .accessibilityIdentifier("jump-to-latest-count")
    }
}
