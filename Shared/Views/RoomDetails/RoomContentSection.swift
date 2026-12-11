import SwiftUI

/// What the room holds besides the conversation: its shared photos and videos, links and files,
/// and the messages the person starred in it.
struct RoomContentSection: View {
    let room: RoomInfo
    /// Closes the details, so a message opened from here shows in its room.
    let close: () -> Void
    @State private var starred = false

    var body: some View {
        Section {
            NavigationLink {
                SharedContentView(room: room, close: close)
            } label: {
                RowLabel("Media, links and files", systemImage: "photo.on.rectangle")
            }
            .accessibilityIdentifier("shared-content")
            Button { starred = true } label: { RowLabel("Starred messages", systemImage: "star") }
                .rowButton()
                .accessibilityIdentifier("room-starred")
        }
        .themedRows()
        .sheet(isPresented: $starred) { StarredView(roomId: room.roomId, opened: close).themed() }
    }
}

/// The room's photos and videos in a grid, its links and its files, from the messages this device
/// holds; a tap opens the message in the conversation.
private struct SharedContentView: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let room: RoomInfo
    let close: () -> Void
    @State private var kind = SharedTab.media
    @State private var messages: [ChatMessage] = []

    var body: some View {
        let items = SharedContent.items(kind, in: messages)
        GroupedList {
            Section {
                Picker("Show", selection: $kind) {
                    ForEach(SharedTab.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("shared-kind")
            }
            .themedRows()
            Section {
                ForEach(items) { item in
                    Button { open(item.message) } label: { SharedRow(item: item) }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("shared-item")
                }
            } footer: {
                if items.isEmpty { SectionFooter(kind.empty) }
            }
            .themedRows()
        }
        .themedList()
        .themedTitle("Media, links and files")
        .task { messages = await session.heldMessages(in: room.roomId) }
    }

    private func open(_ message: ChatMessage) {
        close()
        session.show(roomId: message.roomId, messageId: message.id)
    }
}

private struct SharedRow: View {
    @Environment(\.theme) private var theme
    let item: SharedContent.Item

    var body: some View {
        HStack(spacing: Space.md) {
            Image(systemName: item.symbol).foregroundStyle(theme.palette.tint).frame(width: Size.touch)
            VStack(alignment: .leading, spacing: Space.xs / 2) {
                Text(verbatim: item.title).font(theme.level(.body)).foregroundStyle(theme.palette.ink).lineLimit(1).truncationMode(.middle)
                Text(verbatim: item.detail).font(theme.level(.meta)).foregroundStyle(theme.palette.muted)
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
    }
}

enum SharedTab: CaseIterable {
    case media, links, files

    var title: LocalizedStringResource {
        switch self {
        case .media: "Media"
        case .links: "Links"
        case .files: "Files"
        }
    }

    var empty: LocalizedStringResource {
        switch self {
        case .media: "No photos or videos in this room on this device."
        case .links: "No links in this room on this device."
        case .files: "No files in this room on this device."
        }
    }
}

/// What a room shared, newest first, each tied to the message it came in.
enum SharedContent {
    struct Item: Identifiable {
        let id: String
        let message: ChatMessage
        let title: String
        let detail: String
        let symbol: String
    }

    static func items(_ kind: SharedTab, in messages: [ChatMessage]) -> [Item] {
        messages.filter { !$0.deleted }.reversed().flatMap { message -> [Item] in
            let when = MessageTime.date(message.at)?.formatted(date: .abbreviated, time: .omitted) ?? ""
            let detail = "\(message.authorName) · \(when)"
            switch kind {
            case .media:
                return message.attachments.filter { $0.kind == .image || $0.kind == .video }.map { attachment in
                    Item(id: attachment.id, message: message, title: attachment.name ?? QuoteText.excerpt(of: message), detail: detail,
                         symbol: attachment.kind == .video ? "video" : "photo")
                }
            case .links:
                return MessageLinks.links(in: message.text).filter { $0.1.scheme?.hasPrefix("http") == true }.enumerated().map { index, link in
                    Item(id: "\(message.id)/\(index)", message: message, title: link.1.absoluteString, detail: detail, symbol: "link")
                }
            case .files:
                return message.attachments.filter { $0.kind == .file || $0.kind == .audio || $0.kind == .voice }.map { attachment in
                    Item(id: attachment.id, message: message, title: attachment.name ?? QuoteText.excerpt(of: message), detail: detail,
                         symbol: attachment.kind == .file ? "doc" : "waveform")
                }
            }
        }
    }
}
