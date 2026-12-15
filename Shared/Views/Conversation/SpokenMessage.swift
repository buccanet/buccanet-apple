import SwiftUI

/// With VoiceOver on, a message is one element that reads its author, time, text and reactions,
/// and offers Reply, React, Copy and Forward as its actions. A message that holds something to
/// open or answer, such as a file, a poll, an event or a card, keeps those parts reachable inside
/// it. Without VoiceOver the bubble keeps its parts, each reachable by itself.
struct SpokenMessage: ViewModifier {
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(ConversationController.self) private var controller
    let message: ChatMessage
    let allowed: MessageActions?
    let frame: () -> CGRect

    func body(content: Content) -> some View {
        if voiceOver && message.system == nil {
            content
                .accessibilityElement(children: MessageSpeech.keepsParts(message) ? .contain : .ignore)
                .accessibilityLabel(MessageSpeech.label(message))
                .accessibilityActions {
                    if controller.mayWrite { Button("Reply") { controller.answer(message) } }
                    if allowed?.replyPrivately == true { Button("Reply privately") { controller.replyPrivately(message) } }
                }
                .accessibilityAction(named: "React") { controller.open(message, at: frame()) }
                .accessibilityAction(named: "Copy") { controller.copy([message]) }
                .accessibilityAction(named: "Forward") { controller.forward([message], waiting: allowed?.forwardNeedsDownload == true ? [message] : []) }
                // The face beside the message is inside it now; its card opens from here.
                .modifier(AboutAuthorAction(message: message))
        } else {
            content
        }
    }
}

/// What VoiceOver reads for a message, in the order a person reads a bubble.
enum MessageSpeech {
    /// The action that opens the author's card, for someone else's message.
    static func aboutAuthor(_ message: ChatMessage) -> String? {
        message.own ? nil : String(localized: "About \(message.authorName)")
    }

    /// A message with parts of its own to act on: they stay reachable inside the message, Read
    /// more of a long text among them.
    static func keepsParts(_ message: ChatMessage) -> Bool {
        guard !message.deleted else { return false }
        return !message.attachments.isEmpty || message.poll != nil || message.event != nil || message.contact != nil
            || message.linkPreview != nil || TextFold.mayFold(message.text)
    }

    static func label(_ message: ChatMessage) -> String {
        var parts = [message.own ? String(localized: "You") : message.authorName]
        parts.append(MessageTime.clock(message.at, twentyFour: false))
        if let quote = message.replyTo { parts.append(QuoteText.heading(quote)) }
        if message.deleted {
            parts.append(String(localized: "This message was deleted"))
        } else {
            let line = MediaWording.line(message)
            if !line.isEmpty { parts.append(line) }
        }
        let reactions = message.reactions.map { "\($0.emoji) \($0.count)" }
        if !reactions.isEmpty { parts.append(String(localized: "Reactions: \(reactions.formatted(.list(type: .and)))")) }
        if message.editedAt != nil { parts.append(String(localized: "Edited")) }
        return parts.joined(separator: ", ")
    }
}

/// "About <author>" among a message's actions, for someone else's message.
private struct AboutAuthorAction: ViewModifier {
    @Environment(ConversationController.self) private var controller
    let message: ChatMessage

    func body(content: Content) -> some View {
        if let name = MessageSpeech.aboutAuthor(message) {
            content.accessibilityAction(named: name) { controller.sheet = .member(message.senderDeviceId) }
        } else {
            content
        }
    }
}
