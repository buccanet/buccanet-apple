import SwiftUI

/// What the person does to a room from the list: a context menu on both platforms, from a long
/// press on the iPhone and a secondary click on the Mac, and swipes on the iPhone. The menu keeps
/// reversible actions together and the lock in a group of its own.
struct RoomActions: ViewModifier {
    @Environment(Session.self) private var session
    let room: RoomInfo
    /// Asks for the name of a new list, which then holds this room.
    let newList: (RoomInfo) -> Void

    func body(content: Content) -> some View {
        content
            .contextMenu { RoomMenu(room: room, newList: newList) }
            #if os(iOS)
            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                Button { run { await session.setUnread(room, !unread) } } label: {
                    Label(unread ? "Read" : "Unread", systemImage: unread ? "envelope.open" : "envelope.badge")
                }
                .tint(.blue)
                Button { run { await session.setPinned(room, room.pinnedAtMs == nil) } } label: {
                    Label(room.pinnedAtMs == nil ? "Pin" : "Unpin", systemImage: room.pinnedAtMs == nil ? "pin" : "pin.slash")
                }
                .tint(.orange)
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                Button { run { await session.setArchived(room, !room.archived) } } label: {
                    Label(room.archived ? "Unarchive" : "Archive", systemImage: room.archived ? "tray.and.arrow.up" : "archivebox")
                }
                .tint(.gray)
                Button { run { await session.setNotifications(room, room.notifications == .off ? .every : .off) } } label: {
                    Label(room.notifications == .off ? "Unmute" : "Mute", systemImage: room.notifications == .off ? "bell" : "bell.slash")
                }
                .tint(.indigo)
            }
            #endif
    }

    private var unread: Bool { room.unread > 0 || room.markedUnread }

    private func run(_ change: @escaping () async -> Void) {
        Task { await change() }
    }
}

/// The room's menu: pin, archive, mark, notifications and lists, then the lock.
struct RoomMenu: View {
    @Environment(Session.self) private var session
    let room: RoomInfo
    let newList: (RoomInfo) -> Void

    var body: some View {
        let unread = room.unread > 0 || room.markedUnread
        Button(room.pinnedAtMs == nil ? "Pin" : "Unpin", systemImage: room.pinnedAtMs == nil ? "pin" : "pin.slash") {
            Task { await session.setPinned(room, room.pinnedAtMs == nil) }
        }
        .accessibilityIdentifier("room-pin")
        Button(room.archived ? "Unarchive" : "Archive", systemImage: room.archived ? "tray.and.arrow.up" : "archivebox") {
            Task { await session.setArchived(room, !room.archived) }
        }
        .accessibilityIdentifier("room-archive")
        Button(unread ? "Mark as read" : "Mark as unread", systemImage: unread ? "envelope.open" : "envelope.badge") {
            Task { await session.setUnread(room, !unread) }
        }
        .accessibilityIdentifier("room-mark")
        notifications
        lists
        Divider()
        lock
    }

    private var notifications: some View {
        Menu {
            ForEach(NotificationLevels.all, id: \.self) { level in
                Toggle(NotificationLevels.label(level), isOn: Binding(get: { room.notifications == level }, set: { on in
                    if on { Task { await session.setNotifications(room, level) } }
                }))
            }
        } label: {
            Label("Notifications", systemImage: NotificationLevels.symbol(room.notifications) ?? "bell")
        }
        .accessibilityIdentifier("room-notifications")
    }

    private var lists: some View {
        Menu {
            ForEach(session.lists, id: \.id) { list in
                Toggle(list.name, isOn: Binding(get: { room.lists.contains(list.id) }, set: { _ in
                    Task { await session.toggle(room, in: list) }
                }))
            }
            if !session.lists.isEmpty { Divider() }
            Button("New list", systemImage: "plus") { newList(room) }
        } label: {
            Label("Add to list", systemImage: "tray.full")
        }
        .accessibilityIdentifier("room-lists")
    }

    private var lock: some View {
        Button(room.locked ? "Remove lock" : "Lock", systemImage: room.locked ? "lock.open" : "lock") {
            Task { await toggleLock() }
        }
        .accessibilityIdentifier("room-lock")
    }

    /// Locking needs a device that can check the person; taking the lock off asks for that check.
    private func toggleLock() async {
        if room.locked {
            guard await RoomLocks.check(String(localized: "Remove the lock of this chat")) == .opened else { return }
            await session.setLocked(room, false)
        } else if RoomLocks.available {
            await session.setLocked(room, true)
        } else {
            session.notice = String(localized: "Set a passcode on this device to lock chats.")
        }
    }
}
