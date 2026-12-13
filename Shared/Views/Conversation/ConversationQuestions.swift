import SwiftUI

/// The questions a change asks before it acts: how long a pin lasts, which deletion the person
/// means, and whether to leave the room. Each is the platform's own dialog, inside the app.
struct ConversationQuestions: ViewModifier {
    @Bindable var controller: ConversationController

    func body(content: Content) -> some View {
        content.confirmationDialog(title, isPresented: asking, titleVisibility: .visible, presenting: controller.question) { question in
            switch question {
            case let .pin(message): pinChoices(message)
            case let .delete(messages, everyone): deleteChoices(messages, everyone: everyone)
            case let .leave(roomId):
                Button("Leave", role: .destructive) { controller.leave(roomId) }.accessibilityIdentifier("confirm-leave")
                Button("Cancel", role: .cancel) {}
            }
        } message: { question in
            if case let .delete(messages, everyone) = question, !everyone, messages.count > 1 {
                Text("Some of these messages can only be deleted for you.")
            } else if case .leave = question {
                Text("You stop receiving its messages and can no longer write in it. This device deletes the room's keys, and the room leaves your list. Others keep what was said.")
            }
        }
    }

    private var asking: Binding<Bool> {
        Binding { controller.question != nil } set: { if !$0 { controller.question = nil } }
    }

    private var title: String {
        switch controller.question {
        case .pin?: String(localized: "Pin for")
        case let .delete(messages, _)?: messages.count == 1 ? String(localized: "Delete message?") : String(localized: "Delete \(messages.count) messages?")
        case .leave?: String(localized: "Leave this room?")
        case nil: ""
        }
    }

    @ViewBuilder
    private func pinChoices(_ message: ChatMessage) -> some View {
        Button("24 hours") { controller.pin(message, for: .seconds(86_400)) }
            .accessibilityIdentifier("pin-24h")
        Button("7 days") { controller.pin(message, for: .seconds(604_800)) }
            .accessibilityIdentifier("pin-7d")
        Button("30 days") { controller.pin(message, for: .seconds(2_592_000)) }
            .accessibilityIdentifier("pin-30d")
        Button("Cancel", role: .cancel) {}
    }

    /// Delete for everyone first when every message allows it; Delete for me always.
    @ViewBuilder
    private func deleteChoices(_ messages: [ChatMessage], everyone: Bool) -> some View {
        if everyone {
            Button("Delete for everyone", role: .destructive) {
                controller.deleteForEveryone(messages)
                controller.endSelecting()
            }
            .accessibilityIdentifier("delete-everyone")
        }
        Button("Delete for me", role: .destructive) {
            controller.deleteForMe(messages)
            controller.endSelecting()
        }
        .accessibilityIdentifier("delete-me")
        Button("Cancel", role: .cancel) {}
    }
}
