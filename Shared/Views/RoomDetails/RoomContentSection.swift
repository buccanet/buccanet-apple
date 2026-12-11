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
    @State private var query = ""

    var body: some View {
        let items = SharedContent.items(kind, in: messages).filter { query.isEmpty || $0.title.localizedStandardContains(query) || $0.detail.localizedStandardContains(query) }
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
        .searchable(text: $query, prompt: Text("Search in \(Text(kind.title))"))
        .themedTitle("Media, links and files")
        .task(id: kind) { messages = await session.shared(kind.core, in: room.roomId) }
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

/// The kinds of things a room shared, as the core files them.
enum SharedTab: CaseIterable {
    case media, files, voice, links, polls

    var core: SharedKind {
        switch self {
        case .media: .media
        case .files: .files
        case .voice: .voice
        case .links: .links
        case .polls: .polls
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .media: "Media"
        case .files: "Files"
        case .voice: "Voice"
        case .links: "Links"
        case .polls: "Polls"
        }
    }

    var empty: LocalizedStringResource {
        switch self {
        case .media: "No photos or videos in this room on this device."
        case .files: "No files in this room on this device."
        case .voice: "No voice messages in this room on this device."
        case .links: "No links in this room on this device."
        case .polls: "No polls in this room on this device."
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
        messages.filter { !$0.deleted }.sorted(by: MessageCopy.chronological).reversed().flatMap { message -> [Item] in
            let when = MessageTime.date(message.at)?.formatted(date: .abbreviated, time: .omitted) ?? ""
            let detail = "\(message.authorName) · \(when)"
            switch kind {
            case .media: return attachments(message, [.image, .video], detail)
            case .files: return attachments(message, [.file, .audio], detail)
            case .voice: return attachments(message, [.voice], detail)
            case .links:
                return MessageLinks.links(in: message.text).filter { $0.1.scheme?.hasPrefix("http") == true }.enumerated().map { index, link in
                    Item(id: "\(message.id)/\(index)", message: message, title: link.1.absoluteString, detail: detail, symbol: "link")
                }
            case .polls:
                return message.poll.map { [Item(id: message.id, message: message, title: $0.question, detail: detail, symbol: "chart.bar.xaxis")] } ?? []
            }
        }
    }

    private static func attachments(_ message: ChatMessage, _ kinds: Set<AttachmentKind>, _ detail: String) -> [Item] {
        message.attachments.filter { kinds.contains($0.kind) }.map { attachment in
            Item(id: attachment.id, message: message, title: attachment.name ?? MediaWording.line(message), detail: detail, symbol: symbol(attachment.kind))
        }
    }

    private static func symbol(_ kind: AttachmentKind) -> String {
        switch kind {
        case .image: "photo"
        case .video: "video"
        case .voice, .audio: "waveform"
        case .file: "doc"
        }
    }
}
