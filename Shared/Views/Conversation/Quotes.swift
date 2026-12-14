import SwiftUI

/// What a quote shows of the message it answers.
enum QuoteText {
    /// The quote a reply carries, from the message it answers.
    static func quote(of message: ChatMessage) -> Quote {
        Quote(id: message.id, authorName: message.authorName, excerpt: excerpt(of: message), available: true, deleted: message.deleted, own: message.own, origin: nil)
    }

    /// Who a quote is from: "You" for the person's own message.
    static func author(_ quote: Quote) -> String {
        quote.own ? String(localized: "You") : quote.authorName
    }

    /// What heads a quote: "Replying to <author>", with the room it came from for a private reply.
    static func heading(_ quote: Quote) -> String {
        guard let origin = quote.origin else { return String(localized: "Replying to \(author(quote))") }
        return String(localized: "Replying to \(author(quote)) · \(origin.roomTitle ?? String(localized: "a room"))")
    }

    /// What a reply card says of its quote: its excerpt, or why it can no longer show.
    static func card(_ quote: Quote) -> String {
        if quote.deleted { return String(localized: "This message was deleted") }
        if !quote.available { return String(localized: "This message is no longer on this device") }
        return quote.excerpt
    }

    /// A message's text for a quote card; a poll, an event, or media without a caption reads as what it is.
    static func excerpt(of message: ChatMessage) -> String {
        if message.deleted { return String(localized: "This message was deleted") }
        if let poll = message.poll { return String(localized: "Poll: \(poll.question)") }
        if let event = message.event { return String(localized: "Event: \(event.info.title)") }
        return MediaWording.line(message)
    }
}

/// The message a reply answers, inside the reply's bubble: its author and an excerpt behind a
/// coloured edge. A tap jumps to it; a deleted one says so and stays put.
struct QuoteInBubble: View {
    @Environment(ConversationController.self) private var controller
    @Environment(\.theme) private var theme
    let quote: Quote
    let ink: Color

    var body: some View {
        Button { controller.jump(to: quote) } label: {
            HStack(spacing: Space.sm) {
                Rectangle().fill(theme.palette.tint).frame(width: 3)
                VStack(alignment: .leading, spacing: Space.xs / 2) {
                    Text(verbatim: quote.origin == nil ? QuoteText.author(quote) : QuoteText.heading(quote))
                        .font(theme.level(.small, .semibold))
                        .foregroundStyle(theme.terminal ? theme.palette.tint : ink)
                    Text(quote.deleted ? AttributedString(String(localized: "This message was deleted")) : MessageFormatting.excerpt(quote.excerpt))
                        .font(theme.level(.secondary))
                        .italic(quote.deleted)
                        .foregroundStyle(ink.opacity(0.8))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                .padding(.vertical, Space.xs)
                Spacer(minLength: 0)
            }
            .fixedSize(horizontal: false, vertical: true)
            .background(ink.opacity(0.08), in: RoundedRectangle(cornerRadius: theme.terminal ? Radius.terminal : Radius.tail))
            .clipShape(RoundedRectangle(cornerRadius: theme.terminal ? Radius.terminal : Radius.tail))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(quote.origin == nil
            ? String(localized: "Reply to \(QuoteText.author(quote)): \(quote.excerpt)")
            : "\(QuoteText.heading(quote)): \(quote.excerpt)")
        .accessibilityHint(quote.available && !quote.deleted ? String(localized: "Shows the message") : "")
        .accessibilityIdentifier("quote")
    }
}
