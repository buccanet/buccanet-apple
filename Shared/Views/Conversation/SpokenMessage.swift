import SwiftUI

/// With VoiceOver on, a message is one element that reads its author, time, text and reactions,
/// and offers Reply, React, Copy and Forward as its actions. Without it the bubble keeps its parts,
/// each reachable by itself.
struct SpokenMessage: ViewModifier {
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(ConversationController.self) private var controller
    let message: ChatMessage
    let allowed: MessageActions?
    let frame: () -> CGRect

    func body(content: Content) -> some View {
        if voiceOver && message.system == nil {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(MessageSpeech.label(message))
                .accessibilityAction(named: "Reply") { controller.answer(message) }
                .accessibilityAction(named: "React") { controller.open(message, at: frame()) }
                .accessibilityAction(named: "Copy") { controller.copy([message]) }
                .accessibilityAction(named: "Forward") { controller.forward([message], waiting: allowed?.forwardNeedsDownload == true ? [message] : []) }
        } else {
            content
        }
    }
}

/// What VoiceOver reads for a message, in the order a person reads a bubble.
enum MessageSpeech {
    static func label(_ message: ChatMessage) -> String {
        var parts = [message.own ? String(localized: "You") : message.authorName]
        parts.append(MessageTime.clock(message.at, twentyFour: false))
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
