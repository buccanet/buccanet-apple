import SwiftUI

private let timeColumn: CGFloat = 50

/// Who wrote a Terminal line: me in phosphor green, agents in cyan, everyone else in light grey.
private func ink(_ palette: Palette, own: Bool, kind: DeviceKind) -> Color {
    if own { return palette.action }
    return kind == .agent ? palette.agentInk : palette.ink
}

/// A message in the Terminal preset: a timed line, the handle on the first line of a run, no bubble.
/// The person's own lines end their handle with how far the text got; a failed one offers Retry
/// and Discard beside it.
struct TerminalMessage: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let row: MessageRow
    let myName: String
    let actions: MessageCommands

    var body: some View {
        let message = row.message
        let color = ink(theme.palette, own: message.own, kind: message.authorKind)
        HStack(alignment: .top, spacing: 0) {
            TimedLine(time: messageTime(message, twentyFour: true)) {
                if row.firstInRun {
                    HandleLine(name: message.own ? myName : message.authorName, kind: message.authorKind, ink: color, delivery: message.delivery)
                }
                if message.forwarded && !message.deleted { ForwardedLabel(ink: theme.palette.muted) }
                if let quote = message.replyTo, !message.deleted { QuoteInBubble(quote: quote, ink: theme.palette.muted) }
                if !message.deleted {
                    if !message.attachments.isEmpty { MessageAttachments(message: message) }
                    if let poll = message.poll { PollCard(message: message, poll: poll) }
                    if let event = message.event { EventCard(message: message, event: event) }
                    if let preview = message.linkPreview { LinkPreviewCard(preview: preview, ink: theme.palette.ink) }
                }
                if (!message.text.isEmpty && message.poll == nil && message.event == nil) || message.deleted || !row.firstInRun {
                    Text(lineText(message))
                        .font(theme.level(.body))
                        .italic(message.unreadable || message.deleted)
                        .foregroundStyle(message.unreadable || message.deleted ? theme.palette.muted : color)
                        .tint(color)
                        .bubbleTextSelection()
                }
                if message.unsupported {
                    Text("Update Buccanet to see this message").font(theme.level(.small).italic()).foregroundStyle(theme.palette.muted)
                }
                if message.reactions.contains(where: { $0.count > 0 }) && !message.deleted {
                    ReactionPills(message: message)
                }
            }
            if message.delivery == .failed { FailedMarker(message: message, actions: actions) }
        }
        .bubbleFrame()
        .padding(.top, row.firstInRun ? Space.md : Space.xs)
    }

    /// The text with its links; a line of mine under the first of its run ends with its own status.
    private func lineText(_ message: ChatMessage) -> AttributedString {
        var text = if message.deleted {
            AttributedString(String(localized: "this message was deleted"))
        } else if message.unreadable {
            AttributedString(message.text)
        } else {
            MessageFormatting.attributed(message.text, mentions: session.mentions(in: message), everyone: message.mentionsAll)
        }
        var marks = AttributedString(TerminalMarks.of(message))
        marks.foregroundColor = theme.palette.muted
        text += marks
        if !row.firstInRun, let delivery = message.delivery {
            var tail = AttributedString("  " + delivery.label.lowercased())
            tail.foregroundColor = statusInk(delivery, theme.palette)
            text += tail
        }
        return text
    }
}

/// The colour of a status after a handle or a line: the accent once read, the error once failed.
private func statusInk(_ delivery: Delivery, _ palette: Palette) -> Color {
    switch delivery {
    case .read: palette.readTick
    case .failed: palette.error
    default: palette.muted
    }
}

private struct TimedLine<Content: View>: View {
    @Environment(\.theme) private var theme
    let time: String
    @ViewBuilder let content: Content

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            Text(time)
                .font(theme.level(.meta))
                .foregroundStyle(theme.palette.muted)
                .frame(width: timeColumn, alignment: .leading)
                .padding(.top, Space.xs / 2)
            Rectangle().fill(theme.palette.separator).frame(width: 1)
            VStack(alignment: .leading, spacing: Space.xs / 2) { content }
                .padding(.leading, Space.md)
            Spacer(minLength: 0)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct HandleLine: View {
    @Environment(\.theme) private var theme
    let name: String
    let kind: DeviceKind
    let ink: Color
    let delivery: Delivery?

    var body: some View {
        var handle = AttributedString(ConversationModel.handle(name))
        handle.font = theme.level(.body, .bold)
        var line = handle
        if kind == .agent { line += AttributedString(" [ai]") }
        if let delivery {
            var tail = AttributedString("  " + delivery.label.lowercased())
            tail.foregroundColor = statusInk(delivery, theme.palette)
            line += tail
        }
        return Text(line).font(theme.level(.body)).foregroundStyle(ink)
    }
}

/// The marks a Terminal line ends with: edited, starred, pinned, disappearing.
enum TerminalMarks {
    static func of(_ message: ChatMessage) -> String {
        var marks: [String] = []
        if message.editedAt != nil && !message.deleted { marks.append(String(localized: "(edited)")) }
        if message.starred { marks.append("★") }
        if message.pinned { marks.append(String(localized: "[pinned]")) }
        if message.expiresAtMs != nil { marks.append("⏱") }
        return marks.isEmpty ? "" : "  " + marks.joined(separator: " ")
    }
}
