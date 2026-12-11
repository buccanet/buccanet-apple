import SwiftUI

/// A message's actions over the conversation: the rest dims slightly while the pressed bubble
/// stays where it is, the reaction bar sits above it, or below when the top is too close, and the
/// actions sit under it, or above when the bottom is too close. A tap outside, Escape or an action
/// closes it. Nothing moves in the conversation.
struct MessageFocusOverlay: View {
    /// The coordinate space bubbles report their frame in.
    static let space = "conversation"

    @Environment(ConversationController.self) private var controller
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let focused: FocusedMessage
    let room: RoomInfo
    @State private var menuSize = CGSize(width: 240, height: 320)

    private static let margin = Space.sm
    private static let barSize = CGSize(width: 7 * Size.touch + 6 * Space.xs + 2 * Space.sm, height: Size.touch + 2 * Space.xs)

    var body: some View {
        GeometryReader { geometry in
            let place = Placement(bubble: focused.frame, area: geometry.size, bar: Self.barSize, menu: menuSize, margin: Self.margin)
            ZStack(alignment: .topLeading) {
                Dim(hole: focused.frame, radius: theme.terminal ? Radius.terminal : Radius.bubble)
                    .fill(Color.black.opacity(0.28), style: FillStyle(eoFill: true))
                    .contentShape(Rectangle())
                    .onTapGesture(perform: close)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityLabel("Close")
                    .accessibilityIdentifier("message-actions-close")
                ScrollView {
                    actionList
                        .fixedSize()
                        .onGeometryChange(for: CGSize.self) { $0.size } action: { menuSize = $0 }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(width: menuSize.width, height: place.menuHeight)
                .position(place.menuCenter)
                if focused.allowed?.react == true && !focused.message.deleted {
                    ReactionBar(message: focused.message) { controller.react($0, to: focused.message) } more: {
                        controller.focused = nil
                        controller.sheet = .emoji(focused.message)
                    }
                    .fixedSize()
                    .position(place.barCenter)
                    .transition(.scale(scale: 0.85).combined(with: .opacity))
                }
            }
        }
        .background {
            Button("Close", action: close).keyboardShortcut(.cancelAction).hidden()
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: focused.message.id)
    }

    private func close() {
        controller.focused = nil
    }

    private var actionList: some View {
        let items = MessageActionItems.items(
            for: focused.message, allowed: focused.allowed, controller: controller,
            report: Reporting.target(focused.message, in: room), commands: commands
        )
        let palette = theme.palette
        let shape = RoundedRectangle(cornerRadius: theme.terminal ? Radius.terminal : Radius.card, style: .continuous)
        return VStack(spacing: 0) {
            ForEach(items) { item in
                if item.destructive && items.firstIndex(where: \.destructive) == items.firstIndex(where: { $0.id == item.id }) {
                    Rectangle().fill(palette.separator).frame(height: 6)
                }
                Button(action: item.run) {
                    HStack {
                        Text(item.title).font(theme.level(.body))
                        Spacer(minLength: Space.xl)
                        Image(systemName: item.symbol)
                    }
                    .foregroundStyle(item.destructive ? palette.error : palette.ink)
                    .padding(.horizontal, Space.lg)
                    .frame(minWidth: 240, maxWidth: .infinity, minHeight: Size.touch)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .keyboardShortcut(item.key.map { KeyboardShortcut($0, modifiers: []) })
                .accessibilityIdentifier("\(item.id)-message-action")
            }
        }
        .background(palette.ground, in: shape)
        .overlay { shape.strokeBorder(theme.terminal ? palette.action : palette.separator, lineWidth: theme.terminal ? 1 : 0.5) }
        .clipShape(shape)
        .elevation(.floating, terminal: theme.terminal)
    }

    private var commands: MessageCommands {
        MessageCommands(
            report: { controller.sheet = .report($0) },
            retry: { message in Task { await session.retry(message) } },
            discard: { message in Task { await session.discard(message) } }
        )
    }
}

/// Where the reaction bar and the actions go around a bubble inside the visible area.
struct Placement {
    let barCenter: CGPoint
    let menuCenter: CGPoint
    /// The height the actions get; less than they need only when no side of the bubble holds
    /// them, and they scroll then.
    let menuHeight: CGFloat

    init(bubble: CGRect, area: CGSize, bar: CGSize, menu: CGSize, margin: CGFloat) {
        func x(_ width: CGFloat) -> CGFloat {
            let wanted = bubble.midX > area.width / 2 ? bubble.maxX - width / 2 : bubble.minX + width / 2
            return min(max(wanted, width / 2 + margin), max(area.width - width / 2 - margin, width / 2 + margin))
        }
        let barAbove = bubble.minY - bar.height - margin >= margin
        let barY = barAbove ? bubble.minY - margin - bar.height / 2 : min(bubble.maxY + margin + bar.height / 2, area.height - margin - bar.height / 2)
        barCenter = CGPoint(x: x(bar.width), y: max(barY, margin + bar.height / 2))
        // The room under the bubble and the bar, and the room above them.
        let belowTop = (barAbove ? bubble.maxY : barCenter.y + bar.height / 2) + margin
        let aboveBottom = (barAbove ? barCenter.y - bar.height / 2 : bubble.minY) - margin
        let roomBelow = max(area.height - margin - belowTop, 0)
        let roomAbove = max(aboveBottom - margin, 0)
        if menu.height <= roomBelow || roomBelow >= roomAbove {
            menuHeight = min(menu.height, max(roomBelow, Size.touch))
            menuCenter = CGPoint(x: x(menu.width), y: belowTop + menuHeight / 2)
        } else {
            menuHeight = min(menu.height, max(roomAbove, Size.touch))
            menuCenter = CGPoint(x: x(menu.width), y: aboveBottom - menuHeight / 2)
        }
    }
}

/// The dimmed area with a rounded hole where the bubble stands.
private struct Dim: Shape {
    let hole: CGRect
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        path.addRoundedRect(in: hole.insetBy(dx: -Space.xs, dy: -Space.xs), cornerSize: CGSize(width: radius, height: radius))
        return path
    }
}
