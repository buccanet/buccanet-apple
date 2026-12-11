import SwiftUI

/// The reactions under a bubble: one pill per emoji in the order each first appeared, the count
/// beside it past one, the person's own in the accent colour. Past five emoji the last pill shows
/// the rest as a count. A tap opens who reacted. Pills scale in from 0.85 and out again.
struct ReactionPills: View {
    @Environment(ConversationController.self) private var controller
    @Environment(\.theme) private var theme
    let message: ChatMessage

    /// The emoji shown before the rest fold into one pill.
    private static let shown = 5

    var body: some View {
        let reactions = message.reactions.filter { $0.count > 0 }
        Button { controller.sheet = .reactions(message) } label: { pills(reactions) }
            .buttonStyle(.plain)
            .accessibilityLabel(label(reactions))
            .accessibilityHint("Shows who reacted")
            .accessibilityIdentifier("reactions")
    }

    private func pills(_ reactions: [ReactionCount]) -> some View {
        HStack(spacing: Space.xs) {
            ForEach(reactions.prefix(Self.shown), id: \.emoji) { reaction in
                pill(reaction)
                    .transition(.scale(scale: 0.85).combined(with: .opacity))
            }
            if reactions.count > Self.shown {
                let rest = reactions.dropFirst(Self.shown).reduce(0) { $0 + Int($1.count) }
                pillLabel(Text(verbatim: "+\(rest)"), mine: reactions.dropFirst(Self.shown).contains(where: \.mine))
            }
        }
        .animation(.spring(response: 0.18, dampingFraction: 0.6), value: reactions.map(\.emoji))
        .animation(Motion.micro, value: reactions.map(\.count))
        .contentShape(Rectangle())
    }

    private func pill(_ reaction: ReactionCount) -> some View {
        let text = Text(verbatim: reaction.emoji) + Text(verbatim: reaction.count > 1 ? " \(reaction.count)" : "").monospacedDigit()
        return pillLabel(text, mine: reaction.mine)
            .contentTransition(.numericText(value: Double(reaction.count)))
    }

    private func pillLabel(_ text: Text, mine: Bool) -> some View {
        let palette = theme.palette
        let shape = RoundedRectangle(cornerRadius: theme.terminal ? Radius.terminal : Radius.bubble, style: .continuous)
        return text
            .font(theme.level(.small, mine ? .semibold : nil))
            .foregroundStyle(mine ? palette.tint : palette.ink)
            .padding(.horizontal, Space.sm)
            .padding(.vertical, Space.xs / 2)
            .background(mine ? palette.tint.opacity(0.16) : palette.ground, in: shape)
            .overlay { shape.strokeBorder(mine ? palette.tint.opacity(0.6) : palette.separator, lineWidth: 1) }
    }

    private func label(_ reactions: [ReactionCount]) -> String {
        reactions.map { "\($0.emoji) \($0.count)" }.joined(separator: ", ")
    }
}

/// The six quick reactions and More, which opens every emoji. The person's current reaction is
/// marked; choosing it again takes it back. A chosen emoji grows for a moment before the bar closes.
struct ReactionBar: View {
    @Environment(\.theme) private var theme
    let message: ChatMessage
    let react: (String) -> Void
    let more: () -> Void
    @State private var chosen: String?

    var body: some View {
        let mine = message.reactions.first(where: \.mine)?.emoji
        HStack(spacing: Space.xs) {
            ForEach(EmojiCatalog.quick, id: \.self) { emoji in
                Button { choose(emoji) } label: {
                    Text(verbatim: emoji)
                        .font(.system(size: 26))
                        .frame(width: Size.touch, height: Size.touch)
                        .background(mine == emoji ? theme.palette.tint.opacity(0.2) : .clear, in: Circle())
                        .scaleEffect(chosen == emoji ? 1.3 : 1)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(mine == emoji ? String(localized: "Remove \(emoji)") : emoji)
                .accessibilityIdentifier("react-\(emoji)")
            }
            Button(action: more) {
                Image(systemName: "plus")
                    .font(theme.level(.heading))
                    .foregroundStyle(theme.palette.muted)
                    .frame(width: Size.touch, height: Size.touch)
                    .background(theme.palette.quietFill, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("More reactions")
            .accessibilityIdentifier("react-more")
        }
        .padding(.horizontal, Space.sm)
        .padding(.vertical, Space.xs)
        .background(theme.palette.ground, in: Capsule())
        .overlay { if theme.terminal { Capsule().strokeBorder(theme.palette.action, lineWidth: 1) } }
        .elevation(.floating, terminal: theme.terminal)
        .sensoryFeedback(.selection, trigger: chosen)
    }

    private func choose(_ emoji: String) {
        withAnimation(.spring(response: 0.18, dampingFraction: 0.5)) { chosen = emoji }
        Task {
            try? await Task.sleep(for: .milliseconds(160))
            react(emoji)
        }
    }
}
