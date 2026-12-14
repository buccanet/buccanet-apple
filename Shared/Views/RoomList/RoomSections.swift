import SwiftUI

/// The main list: devices and people waiting, the rooms this device asked to join, invitations, the Archived entry, the filter chips,
/// then the rooms the chosen filter keeps, pinned ones first as the core orders them.
struct RoomSections: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    @Binding var filter: RoomFilter
    let now: Date
    let openDevices: () -> Void
    let openArchive: () -> Void
    let naming: (ListNaming) -> Void

    var body: some View {
        let joins = session.pending.filter { $0.code == nil }
        ForEach(session.waitingDevices, id: \.requestId) { request in
            WaitingDeviceRow(request: request, open: openDevices).themedRows()
        }
        if !joins.isEmpty {
            Section {
                ForEach(joins, id: \.requestId) { request in
                    JoinRequestRow(request: request, roomName: roomName(request.roomId))
                }
            } header: {
                SectionTitle("Waiting to join")
            }
            .themedRows()
        }
        WaitingJoinsSection()
        InvitationsSection()
        Section {
            if !session.rooms.isEmpty {
                FilterChips(filter: $filter, naming: naming)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 0, leading: Space.md, bottom: 0, trailing: Space.md))
            }
            let archived = session.rooms.filter(\.archived).count
            if archived > 0 && filter == .all {
                ArchiveEntry(count: archived, open: openArchive)
            }
            let shown = filter.rooms(session.rooms)
            ForEach(shown, id: \.roomId) { room in
                NavigationLink(value: room.roomId) { RoomRow(room: room, now: now) }
                    .modifier(RoomActions(room: room, newList: { naming(.create(room: $0)) }))
            }
            if shown.isEmpty && !session.rooms.isEmpty {
                Text(emptyLine)
                    .font(theme.level(.secondary))
                    .foregroundStyle(theme.palette.muted)
                    .accessibilityIdentifier("filter-empty")
            }
        } header: {
            if others(joins) && !session.rooms.isEmpty { SectionTitle("Chats") }
        }
        .themedRows()
    }

    private var emptyLine: String {
        switch filter {
        case .all: String(localized: "Every room is archived.")
        case .unread: String(localized: "No unread rooms.")
        case .groups: String(localized: "No groups yet.")
        case .list: String(localized: "This list holds no room yet. Add one from a room's menu.")
        }
    }

    private func others(_ joins: [PendingJoin]) -> Bool {
        !joins.isEmpty || !session.invitations.isEmpty || !session.waitingDevices.isEmpty
    }

    private func roomName(_ roomId: String) -> String {
        session.rooms.first { $0.roomId == roomId }.flatMap(session.displayName) ?? String(localized: "your room")
    }
}

/// The row that opens the archive, with how many rooms it holds.
private struct ArchiveEntry: View {
    @Environment(\.theme) private var theme
    let count: Int
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: Space.md) {
                Image(systemName: "archivebox")
                    .font(theme.level(.heading, .regular))
                    .foregroundStyle(theme.palette.muted)
                    .frame(width: Size.avatarRow)
                Text("Archived").font(theme.level(.heading)).foregroundStyle(theme.palette.ink)
                Spacer(minLength: Space.sm)
                Text(verbatim: "\(count)").font(theme.level(.meta, .semibold)).foregroundStyle(theme.palette.muted)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(String(localized: "Archived, \(count) rooms"))
        .accessibilityIdentifier("archived-entry")
    }
}

/// The archive: a way back to the chats, the setting that keeps rooms archived when a message
/// arrives, and the archived rooms.
struct ArchivedSections: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let now: Date
    let close: () -> Void
    let naming: (ListNaming) -> Void
    @State private var keep = false

    var body: some View {
        Section {
            Button(action: close) {
                Label("Chats", systemImage: "chevron.backward")
                    .font(theme.level(.body, .semibold))
                    .foregroundStyle(theme.palette.tint)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("archive-back")
            Toggle("Keep rooms archived", isOn: Binding(get: { keep }, set: { value in
                keep = value
                Task { await session.setKeepArchived(value) }
            }))
            .accessibilityIdentifier("keep-archived")
        } header: {
            SectionTitle("Archived")
        } footer: {
            SectionFooter("With this on, an archived room stays here when a new message arrives.")
        }
        .themedRows()
        .task { keep = await session.keepsArchived() }
        Section {
            ForEach(session.rooms.filter(\.archived), id: \.roomId) { room in
                NavigationLink(value: room.roomId) { RoomRow(room: room, now: now) }
                    .modifier(RoomActions(room: room, newList: { naming(.create(room: $0)) }))
            }
        }
        .themedRows()
    }
}
