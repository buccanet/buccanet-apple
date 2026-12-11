import SwiftUI

/// An event in the conversation: its title, when and where, and who comes.
struct EventCard: View {
    let message: ChatMessage
    let event: EventView

    var body: some View {
        Text(event.info.title)
    }
}
