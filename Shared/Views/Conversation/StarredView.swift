import SwiftUI

/// The messages the person starred, newest first, each under its room and author. A tap opens the
/// room at the message; a message the device no longer holds says so there. With a room, only
/// that room's stars.
struct StarredView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    var roomId: String?
    /// Closes what opened the list too, so the room shows.
    var opened: () -> Void = {}
    @State private var messages: [ChatMessage]?

    var body: some View {
        NavigationStack {
            GroupedList {
                Section {
                    ForEach(messages ?? [], id: \.id) { message in
                        Button { open(message) } label: { row(message) }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("starred-message")
                    }
                } footer: {
                    if messages?.isEmpty == true {
                        SectionFooter("No starred messages. Star a message from its actions to keep it here.")
                    }
                }
                .themedRows()
            }
            .themedList()
            .themedTitle("Starred messages")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .task { messages = await session.starredMessages().filter { roomId == nil || $0.roomId == roomId } }
        .macSheet(width: 460, height: 560)
    }

    private func row(_ message: ChatMessage) -> some View {
        let room = session.rooms.first { $0.roomId == message.roomId }
        return VStack(alignment: .leading, spacing: Space.xs / 2) {
            HStack {
                Text(verbatim: "\(message.own ? String(localized: "You") : message.authorName) · \(room.flatMap(session.displayName) ?? "")")
                    .font(theme.level(.secondary, .semibold))
                    .foregroundStyle(theme.palette.ink)
                    .lineLimit(1)
                Spacer()
                Text(MessageTime.date(message.at)?.formatted(date: .abbreviated, time: .omitted) ?? "")
                    .font(theme.level(.meta))
                    .foregroundStyle(theme.palette.muted)
            }
            Text(verbatim: QuoteText.excerpt(of: message))
                .font(theme.level(.body))
                .foregroundStyle(theme.palette.ink)
                .lineLimit(3)
        }
        .contentShape(Rectangle())
    }

    private func open(_ message: ChatMessage) {
        dismiss()
        opened()
        session.show(roomId: message.roomId, messageId: message.id)
    }
}
