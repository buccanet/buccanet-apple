import SwiftUI

/// What a message's menu does with the session, handed down from the conversation.
struct MessageCommands {
    let report: (ReportTarget) -> Void
    let retry: (ChatMessage) -> Void
    let discard: (ChatMessage) -> Void
}

/// Where a bubble stands in the conversation, written as it moves and read when its actions open.
/// A plain object, so a scroll writes it without drawing the row again.
final class BubbleFrame {
    var frame: CGRect = .zero
}

extension EnvironmentValues {
    @Entry var bubbleFrame: BubbleFrame?
}

extension View {
    /// Marks the view whose frame the message's actions open around.
    func bubbleFrame() -> some View { modifier(ReportsBubbleFrame()) }

    /// A bubble's text selects in place on the Mac. On the iPhone a long press opens the message's
    /// actions, whose Select text shows the text with the system's handles.
    @ViewBuilder
    func bubbleTextSelection() -> some View {
        #if os(macOS)
        textSelection(.enabled)
        #else
        self
        #endif
    }
}

private struct ReportsBubbleFrame: ViewModifier {
    @Environment(\.bubbleFrame) private var box

    func body(content: Content) -> some View {
        content.onGeometryChange(for: CGRect.self) { $0.frame(in: .named(MessageFocusOverlay.space)) } action: { box?.frame = $0 }
    }
}

/// How a person acts on a message. On the iPhone: a long press opens its actions over the dimmed
/// conversation, a double tap reacts with the first quick emoji, and a swipe to the right answers
/// it. On the Mac: a hover shows a quiet ground and an actions button, and a secondary click opens
/// a menu with the quick reactions on top. While messages are selected, a tap selects.
struct MessageMenu: ViewModifier {
    @Environment(ConversationController.self) private var controller
    @Environment(\.theme) private var theme
    let message: ChatMessage
    let report: ReportTarget?
    let actions: MessageCommands
    @State private var box = BubbleFrame()
    @State private var hovered = false
    @State private var allowed: MessageActions?

    func body(content: Content) -> some View {
        let selecting = controller.selection != nil
        let selected = controller.selection?[message.id] != nil
        HStack(spacing: Space.sm) {
            if selecting { SelectionMark(picked: selected) }
            content
                .environment(\.bubbleFrame, box)
                .allowsHitTesting(!selecting)
                .modifier(SwipeToReply(enabled: !selecting && message.seq > 0 && !message.deleted) { controller.answer(message) })
        }
        .contentShape(Rectangle())
        .background(
            (selected ? theme.palette.tint.opacity(0.12) : theme.palette.quietFill.opacity(hovered ? 0.5 : 0)),
            in: RoundedRectangle(cornerRadius: theme.terminal ? Radius.terminal : Radius.tail)
        )
        .overlay {
            if selecting { Color.clear.contentShape(Rectangle()).onTapGesture { controller.toggle(message) } }
        }
        #if os(iOS)
        .onTapGesture(count: 2) { if !selecting { quickReact() } }
        // Above the links of the text, so a long press on a link opens the actions and not the link.
        .highPriorityGesture(
            LongPressGesture(minimumDuration: 0.4, maximumDistance: 10).onEnded { _ in
                if !selecting { controller.open(message, at: box.frame) }
            }
        )
        #else
        .onHover { hovering in
            hovered = hovering
            if hovering && allowed == nil { Task { allowed = await controller.session?.actions(for: message) } }
        }
        .overlay(alignment: message.own ? .leading : .trailing) {
            if hovered && !selecting { hoverButton }
        }
        .contextMenu { if !selecting { contextMenu } }
        #endif
        .accessibilityAction(named: "Actions") { controller.open(message, at: box.frame) }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func quickReact() {
        guard message.seq > 0, !message.deleted, let first = EmojiCatalog.quick.first else { return }
        controller.react(first, to: message)
    }

    #if os(macOS)
    private var hoverButton: some View {
        Button { controller.open(message, at: box.frame) } label: {
            Image(systemName: "face.smiling")
                .font(theme.level(.body))
                .foregroundStyle(theme.palette.muted)
                .frame(width: Size.touch - Space.md, height: Size.touch - Space.md)
                .background(theme.palette.ground, in: Circle())
                .overlay { Circle().strokeBorder(theme.palette.separator, lineWidth: 1) }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, Space.sm)
        .help("React and more")
        .accessibilityLabel("Actions")
        .accessibilityIdentifier("message-actions-button")
    }

    @ViewBuilder
    private var contextMenu: some View {
        if allowed?.react == true && !message.deleted {
            ControlGroup {
                ForEach(EmojiCatalog.quick, id: \.self) { emoji in
                    Button { controller.react(emoji, to: message) } label: { Text(verbatim: emoji) }
                }
                Button { controller.sheet = .emoji(message) } label: { Image(systemName: "plus") }
            }
            .controlGroupStyle(.palette)
        }
        let items = MessageActionItems.items(for: message, allowed: allowed, controller: controller, report: report, commands: actions)
        ForEach(items) { item in
            if item.destructive && items.first(where: \.destructive)?.id == item.id { Divider() }
            Button(role: item.destructive ? .destructive : nil, action: item.run) { Label(item.title, systemImage: item.symbol) }
                .keyboardShortcut(item.key.map { KeyboardShortcut($0, modifiers: []) })
                .accessibilityIdentifier("\(item.id)-message-action")
        }
    }
    #endif
}

/// The mark beside a text that failed: a tap offers Retry and Discard, and the text stays.
struct FailedMarker: View {
    @Environment(\.theme) private var theme
    let message: ChatMessage
    let actions: MessageCommands

    var body: some View {
        Menu {
            if let failure = message.failure { Text(failure) }
            Button("Retry", systemImage: "arrow.clockwise") { actions.retry(message) }
                .accessibilityIdentifier("retry-message")
            Button("Discard", systemImage: "trash", role: .destructive) { actions.discard(message) }
                .accessibilityIdentifier("discard-message")
        } label: {
            Image(systemName: "exclamationmark.circle.fill")
                .font(theme.level(.heading))
                .foregroundStyle(theme.palette.error)
                .frame(width: Size.touch, height: Size.touch)
                .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("Not sent. Retry or discard")
        .accessibilityIdentifier("failed-message")
    }
}
