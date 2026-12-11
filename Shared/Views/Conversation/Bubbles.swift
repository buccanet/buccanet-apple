import SwiftUI

/// Space above a message: tight inside a run, wider where another sender starts.
func gapAbove(firstInRun: Bool) -> CGFloat { firstInRun ? Space.md : Space.xs / 2 }

/// A bubble keeps its round corners, except a smaller one on the sender's side under the last of a run.
private func bubbleShape(own: Bool, lastInRun: Bool) -> UnevenRoundedRectangle {
    let tail = lastInRun ? Radius.tail : Radius.bubble
    return UnevenRoundedRectangle(
        topLeadingRadius: Radius.bubble,
        bottomLeadingRadius: own ? Radius.bubble : tail,
        bottomTrailingRadius: own ? tail : Radius.bubble,
        topTrailingRadius: Radius.bubble,
        style: .continuous
    )
}

/// The time a message shows: when it was written, or Shared for history an admin handed over.
func messageTime(_ message: ChatMessage, twentyFour: Bool) -> String {
    if message.shared { return twentyFour ? String(localized: "shared") : String(localized: "Shared") }
    return MessageTime.clock(message.at, twentyFour: twentyFour)
}

/// A message in the Everyday preset: mine on the right in green, the others on the left beside their avatar.
struct EverydayMessage: View {
    @Environment(\.theme) private var theme
    let row: MessageRow
    /// The author's face, with the photo their member record carries.
    let face: Face
    let actions: MessageActions

    var body: some View {
        let message = row.message
        if message.own {
            OwnBubble(message: message, lastInRun: row.lastInRun, actions: actions)
                .padding(.top, gapAbove(firstInRun: row.firstInRun))
        } else {
            HStack(alignment: .top, spacing: Space.sm) {
                if row.firstInRun {
                    Avatar(face: face, size: Size.avatarMessage)
                } else {
                    Color.clear.frame(width: Size.avatarMessage, height: 1)
                }
                VStack(alignment: .leading, spacing: Space.xs) {
                    if row.firstInRun { AuthorLine(name: message.authorName, agent: message.authorKind == .agent) }
                    theirBubble(message)
                }
                Spacer(minLength: Space.xxl)
            }
            .padding(.top, gapAbove(firstInRun: row.firstInRun))
        }
    }

    private func theirBubble(_ message: ChatMessage) -> some View {
        let palette = theme.palette
        return BubbleMetaLayout {
            BubbleText(text: message.text, ink: palette.ink, unreadable: message.unreadable)
            BubbleMeta(time: messageTime(message, twentyFour: false), delivery: nil, ink: palette.muted)
        }
        .padding(.horizontal, Space.md)
        .padding(.vertical, Space.sm)
        .background(message.authorKind == .agent ? palette.agentBubble : palette.theirBubble, in: bubbleShape(own: false, lastInRun: row.lastInRun))
    }
}

/// My bubble: green on the right with its time and ticks, never my avatar or my name. A text that
/// failed keeps its bubble, with a mark beside it that offers Retry and Discard.
struct OwnBubble: View {
    @Environment(\.theme) private var theme
    let message: ChatMessage
    let lastInRun: Bool
    let actions: MessageActions

    var body: some View {
        let palette = theme.palette
        HStack(spacing: 0) {
            Spacer(minLength: Space.xxl + Space.lg)
            if message.delivery == .failed { FailedMarker(message: message, actions: actions) }
            BubbleMetaLayout {
                BubbleText(text: message.text, ink: palette.onAction, unreadable: false)
                BubbleMeta(time: messageTime(message, twentyFour: false), delivery: message.delivery, ink: palette.ownMeta)
            }
            .padding(.horizontal, Space.md)
            .padding(.vertical, Space.sm)
            .background(palette.action.opacity(message.delivery == .failed ? 0.55 : 1), in: bubbleShape(own: true, lastInRun: lastInRun))
        }
    }
}

/// The text of a bubble, its addresses as links, selectable. A message this device could not
/// decrypt reads as a dimmed notice.
struct BubbleText: View {
    @Environment(\.theme) private var theme
    let text: String
    let ink: Color
    let unreadable: Bool

    var body: some View {
        Text(unreadable ? AttributedString(text) : MessageLinks.attributed(text))
            .font(theme.level(.body))
            .italic(unreadable)
            .foregroundStyle(unreadable ? theme.palette.muted : ink)
            .tint(ink)
            .multilineTextAlignment(.leading)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct AuthorLine: View {
    @Environment(\.theme) private var theme
    let name: String
    let agent: Bool

    var body: some View {
        HStack(spacing: Space.xs) {
            Text(name)
                .font(theme.level(.secondary, .semibold))
                .foregroundStyle(agent ? theme.palette.agentInk : theme.palette.ink)
                .lineLimit(1)
            if agent { AiLabel() }
        }
    }
}
