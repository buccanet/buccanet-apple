import SwiftUI

/// What the search field finds as the person types, read on this device: the rooms whose name
/// matches, the contacts, then the messages newest first with the matching words set apart. A
/// message opens its room at that message; a locked room shows Locked in place of its text. A
/// kind scope keeps the messages of that kind, all of them while the field is empty.
struct SearchResultsView: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let query: String
    let scope: SharedTab?
    /// What the search found for the query, once it ran; the room list runs it as the person types.
    let results: SearchResults?

    /// How long the search waits after a keystroke, so a fast typist starts one search.
    static let pause = Duration.milliseconds(120)

    var body: some View {
        if let results {
            if results.rooms.isEmpty && results.contacts.isEmpty && results.messages.isEmpty {
                Text(nothing)
                    .font(theme.level(.secondary))
                    .foregroundStyle(theme.palette.muted)
                    .accessibilityIdentifier("search-empty")
                    .themedRows()
            } else {
                sections(results)
            }
        }
    }

    private var nothing: String {
        if let scope { return String(localized: scope.nothing) }
        return String(localized: "Nothing matches \(query)")
    }

    @ViewBuilder
    private func sections(_ results: SearchResults) -> some View {
        if !results.rooms.isEmpty {
            Section {
                ForEach(results.rooms, id: \.roomId) { room in
                    NavigationLink(value: room.roomId) { RoomRow(room: room, now: .now) }
                }
            } header: {
                SectionTitle("Chats")
            }
            .themedRows()
        }
        if !results.contacts.isEmpty {
            Section {
                ForEach(results.contacts, id: \.personId) { contact in
                    Button { open(contact) } label: { ContactHit(contact: contact) }
                        .buttonStyle(.plain)
                }
            } header: {
                SectionTitle("Contacts")
            }
            .themedRows()
        }
        if !results.messages.isEmpty {
            Section {
                ForEach(results.messages, id: \.message.id) { hit in
                    Button { session.show(roomId: hit.message.roomId, messageId: hit.message.id) } label: {
                        MessageHit(hit: hit, room: session.rooms.first { $0.roomId == hit.message.roomId })
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("search-message")
                }
            } header: {
                SectionTitle("Messages")
            }
            .themedRows()
        }
    }

    private func open(_ contact: Contact) {
        Task {
            do { try await session.openDirect(contact.personId) } catch { session.notice = ErrorWording.message(for: error) }
        }
    }
}

private struct ContactHit: View {
    @Environment(\.theme) private var theme
    let contact: Contact

    var body: some View {
        HStack(spacing: Space.md) {
            Avatar(face: Face(contact), size: Size.avatarMessage)
            Text(contact.name).font(theme.level(.body)).foregroundStyle(theme.palette.ink)
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
    }
}

/// A message found: its room and author, when it was written, and the excerpt around the match.
private struct MessageHit: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let hit: SearchHit
    let room: RoomInfo?

    var body: some View {
        let message = hit.message
        VStack(alignment: .leading, spacing: Space.xs / 2) {
            HStack(spacing: Space.sm) {
                Text(roomName).font(theme.level(.secondary, .semibold)).foregroundStyle(theme.palette.ink).lineLimit(1)
                Spacer(minLength: Space.xs)
                if let date = MessageTime.date(message.at) {
                    Text(MessageTime.listTime(date, twentyFour: theme.terminal, now: .now))
                        .font(theme.level(.meta))
                        .foregroundStyle(theme.palette.muted)
                }
            }
            excerpt
                .font(theme.level(.secondary))
                .foregroundStyle(theme.palette.muted)
                .lineLimit(2)
        }
        .padding(.vertical, Space.xs)
        .contentShape(Rectangle())
    }

    private var roomName: String {
        room.flatMap(session.displayName) ?? String(localized: "Untitled room")
    }

    @ViewBuilder
    private var excerpt: some View {
        if room?.locked == true {
            Text("Locked")
        } else {
            let cut = SearchHighlight.excerpt(hit.message.text, ranges: hit.ranges)
            let lead = hit.message.own ? String(localized: "You:") : "\(hit.message.authorName):"
            Text(verbatim: lead + " ") + Text(SearchHighlight.attributed(cut.text, ranges: cut.ranges, highlight: theme.palette.tint.opacity(0.22)))
        }
    }
}

/// What the search runs for: the words typed and the kind it keeps to.
struct SearchRequest: Hashable {
    let query: String
    let scope: SharedTab?

    var words: String { query.trimmingCharacters(in: .whitespaces) }
    /// A search runs once words are typed or a kind is chosen.
    var active: Bool { !words.isEmpty || scope != nil }
}

/// The kinds a search can keep to, as scope tags: All, then each kind of content.
struct SearchKindTags: View {
    var body: some View {
        Text("All").tag(SharedTab?.none)
        ForEach(SharedTab.allCases, id: \.self) { Text($0.title).tag(SharedTab?.some($0)) }
    }
}

#if os(macOS)
/// On the Mac, the kinds of a search sit at the head of the sidebar while the search is in use.
struct SidebarSearchKinds: View {
    @Environment(\.isSearching) private var searching
    @Binding var scope: SharedTab?

    var body: some View {
        if searching || scope != nil {
            Picker("Kind", selection: $scope) { SearchKindTags() }
                .pickerStyle(.segmented)
                .labelsHidden()
                .accessibilityIdentifier("search-kinds")
        }
    }
}
#endif
