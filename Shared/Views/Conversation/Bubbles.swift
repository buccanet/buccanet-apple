import SwiftUI

/// Space above a message: tight inside a run, wider where another sender starts.
func gapAbove(firstInRun: Bool) -> CGFloat { firstInRun ? Space.md : Space.xs / 2 }

/// A bubble keeps its round corners, except the tail: a smaller corner at the top on the sender's
/// side of the first message of a run, so one author's messages read as one group.
private func bubbleShape(own: Bool, firstInRun: Bool) -> UnevenRoundedRectangle {
    let tail = firstInRun ? Radius.tail : Radius.bubble
    return UnevenRoundedRectangle(
        topLeadingRadius: own ? Radius.bubble : tail,
        bottomLeadingRadius: Radius.bubble,
        bottomTrailingRadius: Radius.bubble,
        topTrailingRadius: own ? tail : Radius.bubble,
        style: .continuous
    )
}

/// The time a message shows: when it was written, or Shared for history an admin handed over.
func messageTime(_ message: ChatMessage, twentyFour: Bool) -> String {
    if message.shared { return twentyFour ? String(localized: "shared") : String(localized: "Shared") }
    return MessageTime.clock(message.at, twentyFour: twentyFour)
}

/// A message in the Everyday preset: mine on the right in green, the others on the left beside their
/// avatar. The author's face and name open the author; the bubble takes the message's gestures.
struct EverydayMessage: View {
    @Environment(\.theme) private var theme
    @Environment(\.bubbleMaxWidth) private var maxWidth
    @Environment(ConversationController.self) private var controller
    let row: MessageRow
    /// The author's face, with the photo their member record carries.
    let face: Face
    let actions: MessageCommands
    let menu: MessageMenu

    var body: some View {
        let message = row.message
        if message.own {
            OwnBubble(message: message, firstInRun: row.firstInRun, actions: actions)
                .modifier(menu)
                .padding(.top, gapAbove(firstInRun: row.firstInRun))
        } else {
            HStack(alignment: .top, spacing: Space.sm) {
                if row.firstInRun {
                    Button(action: openAuthor) { Avatar(face: face, size: Size.avatarMessage) }
                        .buttonStyle(.plain)
                        .accessibilityLabel(String(localized: "About \(message.authorName)"))
                        .accessibilityIdentifier("author-face")
                } else {
                    Color.clear.frame(width: Size.avatarMessage, height: 1)
                }
                VStack(alignment: .leading, spacing: Space.xs) {
                    if row.firstInRun {
                        Button(action: openAuthor) {
                            AuthorLine(name: message.authorName, authorId: message.senderDeviceId, agent: message.authorKind == .agent)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("author-name")
                    }
                    WithReactions(message: message, alignment: .leading) { theirBubble(message) }
                        .modifier(menu)
                }
                .frame(maxWidth: maxWidth, alignment: .leading)
                Spacer(minLength: Space.xxl)
            }
            .padding(.top, gapAbove(firstInRun: row.firstInRun))
        }
    }

    private func openAuthor() {
        controller.sheet = .member(row.message.senderDeviceId)
    }

    private func theirBubble(_ message: ChatMessage) -> some View {
        let palette = theme.palette
        let fill = message.largeEmojiAlone ? Color.clear : (message.authorKind == .agent ? palette.agentBubble : palette.theirBubble)
        return BubbleContent(message: message, ink: palette.ink, metaInk: palette.muted)
        .padding(.horizontal, Space.md)
        .padding(.vertical, Space.sm)
        .background(fill, in: bubbleShape(own: false, firstInRun: row.firstInRun))
        .bubbleFrame()
    }
}

/// My bubble: green on the right with its time and ticks, never my avatar or my name. A text that
/// failed keeps its bubble, with a mark beside it that offers Retry and Discard.
struct OwnBubble: View {
    @Environment(\.theme) private var theme
    @Environment(\.bubbleMaxWidth) private var maxWidth
    @Environment(\.roomLook) private var look
    let message: ChatMessage
    let firstInRun: Bool
    let actions: MessageCommands

    var body: some View {
        let palette = theme.palette
        let fill = message.largeEmojiAlone ? Color.clear : look.ownFill(palette).opacity(message.delivery == .failed ? 0.55 : 1)
        let ink = message.largeEmojiAlone ? palette.ink : look.ownInk(palette)
        let metaInk = message.largeEmojiAlone ? palette.muted : look.ownMeta(palette)
        HStack(spacing: 0) {
            Spacer(minLength: Space.xxl + Space.lg)
            if message.delivery == .failed { FailedMarker(message: message, actions: actions) }
            WithReactions(message: message, alignment: .trailing) {
                BubbleContent(message: message, ink: ink, metaInk: metaInk)
                    .padding(.horizontal, Space.md)
                    .padding(.vertical, Space.sm)
                    .background(fill, in: bubbleShape(own: true, firstInRun: firstInRun))
                    .bubbleFrame()
            }
            .frame(maxWidth: maxWidth, alignment: .trailing)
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
                if let quote = message.replyTo { QuoteInBubble(quote: quote, ink: ink) }
                if !message.attachments.isEmpty { MessageAttachments(message: message) }
                if let poll = message.poll { PollCard(message: message, poll: poll) }
                if let event = message.event { EventCard(message: message, event: event) }
                if let preview = message.linkPreview { LinkPreviewCard(preview: preview, ink: ink) }
                if let contact = message.contact { ContactCard(message: message, contact: contact, ink: ink) }
            }
            if (message.text.isEmpty || message.poll != nil || message.event != nil || message.contact != nil) && !message.deleted && !message.unsupported {
                // A photo without a caption, a poll or an event keeps its time and ticks on a line of
                // their own; the text a poll or an event carries is for older apps.
                meta.frame(maxWidth: .infinity, alignment: .trailing)
            } else {
                BubbleMetaLayout {
                    BubbleText(message: message, ink: ink)
                    meta
                }
            }
        }
        // Media alone hugs its tiles, so the line of the time ends at their edge.
        .fixedSize(horizontal: mediaAlone, vertical: false)
    }

    /// Media alone or a contact card hug their content, so the line of the time ends at their edge.
    private var mediaAlone: Bool {
        if message.contact != nil && message.replyTo == nil { return true }
        return !message.attachments.isEmpty && message.text.isEmpty && message.poll == nil && message.event == nil && message.replyTo == nil
    }

    private var meta: some View {
        BubbleMeta(message: message, time: messageTime(message, twentyFour: false), ink: metaInk)
    }
}

/// A bubble with its reactions under it, overlapping its lower edge a little. The space they take
/// is reserved, so they never cover the next message.
private struct WithReactions<Bubble: View>: View {
    let message: ChatMessage
    let alignment: HorizontalAlignment
    @ViewBuilder let bubble: Bubble

    var body: some View {
        VStack(alignment: alignment, spacing: -Space.xs) {
            bubble
            if message.reactions.contains(where: { $0.count > 0 }) && !message.deleted {
                ReactionPills(message: message).padding(.horizontal, Space.sm)
            }
        }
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
/// cannot show keeps its fallback text with a note. A long text folds after about 30 lines with
/// Read more, which unfolds it in place, as WhatsApp does.
struct BubbleText: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let message: ChatMessage
    let ink: Color
    @State private var expanded = false
    /// The height the text takes folded, and the height one line more would take: the text runs
    /// past the fold when they differ.
    @State private var shown: CGFloat = 0
    @State private var oneMore: CGFloat = 0

    private var notice: Bool { message.unreadable || message.deleted }
    private var folds: Bool { !expanded && TextFold.mayFold(message.text) && !notice }
    private var font: Font { message.largeEmojiAlone ? LargeEmoji.font(message.largeEmoji) : theme.level(.body) }

    var body: some View {
        let text = self.text
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(text)
                .font(font)
                .italic(notice)
                .foregroundStyle(notice ? (message.own ? ink.opacity(0.8) : theme.palette.muted) : ink)
                .tint(ink)
                .multilineTextAlignment(.leading)
                .lineLimit(folds ? TextFold.lines : nil)
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { shown = $0 }
                .background(alignment: .topLeading) { if folds { measure(text) } }
            if folds && oneMore > shown + 1 {
                Button("Read more") { expanded = true }
                    .buttonStyle(.plain)
                    .font(theme.level(.secondary, .semibold))
                    .foregroundStyle(ink)
                    .accessibilityIdentifier("read-more")
            }
            if message.unsupported {
                Text("Update Buccanet to see this message")
                    .font(theme.level(.small).italic())
                    .foregroundStyle(ink.opacity(0.75))
                    .accessibilityIdentifier("unsupported-note")
            }
        }
    }

    /// The text laid out to one line past the fold, out of sight, to learn whether it runs past.
    private func measure(_ text: AttributedString) -> some View {
        Text(text)
            .font(font)
            .lineLimit(TextFold.lines + 1)
            .fixedSize(horizontal: false, vertical: true)
            .hidden()
            .accessibilityHidden(true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { oneMore = $0 }
    }

    private var text: AttributedString {
        if message.deleted { return AttributedString(String(localized: "This message was deleted")) }
        if message.unreadable { return AttributedString(message.text) }
        return MessageFormatting.attributed(
            message.text, mentions: session.mentions(in: message), everyone: message.mentionsAll, highlight: ink.opacity(0.14)
        )
    }
}

/// Where a long text folds: after 30 lines. A text of fewer than 600 characters and 30 line
/// breaks fits in 30 lines at any width a bubble takes, so it is never measured.
enum TextFold {
    static let lines = 30

    static func mayFold(_ text: String) -> Bool {
        text.unicodeScalars.count > 600 || text.reduce(0) { $1.isNewline ? $0 + 1 : $0 } >= lines
    }
}

private struct AuthorLine: View {
    @Environment(\.theme) private var theme
    @Environment(\.roomLook) private var look
    let name: String
    /// Where the name's colour comes from: the author's device, stable as members come and go.
    let authorId: String
    let agent: Bool

    var body: some View {
        HStack(spacing: Space.xs) {
            Text(name)
                .font(theme.level(.secondary, .semibold))
                .foregroundStyle(agent ? theme.palette.agentInk : theme.palette.authorInk(authorId))
                .lineLimit(1)
            if agent { AiLabel() }
        }
        .padding(.horizontal, look.wallpaperSwatch == nil ? 0 : Space.sm)
        .wallpaperPlate(look, palette: theme.palette)
    }
}

/// A message of 1 to 3 emoji and nothing else, as the core counts them so every app agrees, shows
/// larger and without its bubble.
enum LargeEmoji {
    /// Fewer emoji show larger; each size follows the person's text size.
    static func font(_ count: UInt32) -> Font {
        let size: CGFloat = switch count {
        case 1: 48
        case 2: 40
        default: 34
        }
        return .system(size: size, design: .default)
    }
}

extension ChatMessage {
    /// The message is 1 to 3 emoji alone: no quote, attachment, card or deletion around them.
    var largeEmojiAlone: Bool {
        (1...3).contains(largeEmoji) && !deleted && !unreadable && replyTo == nil && attachments.isEmpty
            && poll == nil && event == nil && contact == nil && linkPreview == nil
    }
}

/// How wide a bubble grows: with its content, up to 80 % of the conversation's width.
enum BubbleWidth {
    static let share: CGFloat = 0.8

    static func most(in width: CGFloat) -> CGFloat {
        width > 0 ? (width * share).rounded() : .infinity
    }
}

extension EnvironmentValues {
    @Entry var bubbleMaxWidth: CGFloat = .infinity
}
