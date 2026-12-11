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
    let actions: MessageCommands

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
        return BubbleContent(message: message, ink: palette.ink, metaInk: palette.muted)
        .padding(.horizontal, Space.md)
        .padding(.vertical, Space.sm)
        .background(message.authorKind == .agent ? palette.agentBubble : palette.theirBubble, in: bubbleShape(own: false, lastInRun: row.lastInRun))
    }
}

/// My bubble: green on the right with its time and ticks, never my avatar or my name. A text that
/// failed keeps its bubble, with a mark beside it that offers Retry and Discard.
struct OwnBubble: View {
    @Environment(\.theme) private var theme
    @Environment(\.roomLook) private var look
    let message: ChatMessage
    let lastInRun: Bool
    let actions: MessageCommands

    var body: some View {
        let palette = theme.palette
        HStack(spacing: 0) {
            Spacer(minLength: Space.xxl + Space.lg)
            if message.delivery == .failed { FailedMarker(message: message, actions: actions) }
            BubbleContent(message: message, ink: look.ownInk(palette), metaInk: look.ownMeta(palette))
            .padding(.horizontal, Space.md)
            .padding(.vertical, Space.sm)
            .background(look.ownFill(palette).opacity(message.delivery == .failed ? 0.55 : 1), in: bubbleShape(own: true, lastInRun: lastInRun))
        }
    }
}

/// What a bubble holds: the forwarded label, its attachments, a poll or an event, then its text
/// with the time and, for the person's own, the ticks. A message deleted for everyone says so in
/// place of all of it.
struct BubbleContent: View {
    let message: ChatMessage
    let ink: Color
    let metaInk: Color

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            if !message.deleted {
                if message.forwarded { ForwardedLabel(ink: metaInk) }
                if !message.attachments.isEmpty { MessageAttachments(message: message) }
                if let poll = message.poll { PollCard(message: message, poll: poll) }
                if let event = message.event { EventCard(message: message, event: event) }
            }
            if message.text.isEmpty && !message.deleted && !message.unsupported {
                // A photo or a poll without a caption keeps its time and ticks on a line of their own.
                meta.frame(maxWidth: .infinity, alignment: .trailing)
            } else {
                BubbleMetaLayout {
                    BubbleText(message: message, ink: ink)
                    meta
                }
            }
        }
    }

    private var meta: some View {
        BubbleMeta(time: messageTime(message, twentyFour: false), delivery: message.delivery, ink: metaInk)
    }
}

/// The small label of a message passed on from another room.
struct ForwardedLabel: View {
    @Environment(\.theme) private var theme
    let ink: Color

    var body: some View {
        Label("Forwarded", systemImage: "arrowshape.turn.up.right")
            .font(theme.level(.small).italic())
            .foregroundStyle(ink)
            .labelStyle(.titleAndIcon)
            .accessibilityIdentifier("forwarded-label")
    }
}

/// The text of a bubble, its addresses as links, selectable. A message this device could not
/// decrypt, or deleted for everyone, reads as a dimmed notice; a kind of message this version
/// cannot show keeps its fallback text with a note.
struct BubbleText: View {
    @Environment(\.theme) private var theme
    let message: ChatMessage
    let ink: Color

    private var notice: Bool { message.unreadable || message.deleted }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(text)
                .font(theme.level(.body))
                .italic(notice)
                .foregroundStyle(notice ? (message.own ? ink.opacity(0.8) : theme.palette.muted) : ink)
                .tint(ink)
                .multilineTextAlignment(.leading)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
            if message.unsupported {
                Text("Update Buccanet to see this message")
                    .font(theme.level(.small).italic())
                    .foregroundStyle(ink.opacity(0.75))
                    .accessibilityIdentifier("unsupported-note")
            }
        }
    }

    private var text: AttributedString {
        if message.deleted { return AttributedString(String(localized: "This message was deleted")) }
        if message.unreadable { return AttributedString(message.text) }
        return MessageLinks.attributed(message.text)
    }
}

private struct AuthorLine: View {
    @Environment(\.theme) private var theme
    @Environment(\.roomLook) private var look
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
        .padding(.horizontal, look.wallpaperSwatch == nil ? 0 : Space.sm)
        .wallpaperPlate(look, palette: theme.palette)
    }
}
