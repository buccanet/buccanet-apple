import SwiftUI

/// A poll in the conversation: its question, its options with their bars and counts.
struct PollCard: View {
    let message: ChatMessage
    let poll: PollView

    var body: some View {
        Text(poll.question)
    }
}
