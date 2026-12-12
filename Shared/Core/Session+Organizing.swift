import Foundation

/// How the person organizes rooms and finds things: pins, the archive, marks, locks, lists and
/// search. Every change applies on each of the person's devices; the core raises RoomUpdated or
/// ListsUpdated, and the list reads the rooms again at once so the row moves without waiting.
extension Session {
    func setPinned(_ room: RoomInfo, _ pinned: Bool) async {
        await organize { try await $0.setRoomPinned(roomId: room.roomId, pinned: pinned) }
    }

    func setArchived(_ room: RoomInfo, _ archived: Bool) async {
        await organize { try await $0.setArchived(roomId: room.roomId, archived: archived) }
    }

    /// Marks a room unread as a reminder, a mark of the person's devices alone that takes back
    /// no read receipt; or reads it up to its newest message, which also clears the mark.
    func setUnread(_ room: RoomInfo, _ unread: Bool) async {
        if unread {
            await organize { try await $0.setMarkedUnread(roomId: room.roomId, unread: true) }
        } else {
            await markRead(room.roomId, upTo: room.lastSeq)
            await refreshRooms()
        }
    }

    func setLocked(_ room: RoomInfo, _ locked: Bool) async {
        await organize { try await $0.setRoomLocked(roomId: room.roomId, locked: locked) }
    }

    func setNotifications(_ room: RoomInfo, _ level: NotificationLevel) async {
        await organize { try await $0.setRoomNotifications(roomId: room.roomId, level: level) }
    }

    /// Puts a room in a list, or takes it out, keeping its other lists.
    func toggle(_ room: RoomInfo, in list: ChatList) async {
        var lists = room.lists
        if let index = lists.firstIndex(of: list.id) { lists.remove(at: index) } else { lists.append(list.id) }
        await organize { try await $0.setRoomLists(roomId: room.roomId, lists: lists) }
    }

    /// Makes a list, and puts a room in it when one is given.
    @discardableResult
    func createList(_ name: String, with room: RoomInfo? = nil) async -> ChatList? {
        guard let client else { return nil }
        do {
            let list = try await client.createList(name: name)
            lists = await client.lists()
            if let room { await toggle(room, in: list) }
            return list
        } catch {
            notice = ErrorWording.message(for: error)
            return nil
        }
    }

    func renameList(_ list: ChatList, to name: String) async {
        await organize { try await $0.renameList(id: list.id, name: name) }
    }

    func deleteList(_ list: ChatList) async {
        await organize { try await $0.deleteList(id: list.id) }
    }

    func keepsArchived() async -> Bool {
        await client?.keepArchived() ?? false
    }

    func setKeepArchived(_ keep: Bool) async {
        await organize { try await $0.setKeepArchived(keep: keep) }
    }

    /// Rooms, contacts and messages that match every word, read on this device alone.
    func search(_ query: String) async -> SearchResults? {
        await client?.search(query: query)
    }

    /// The messages of one kind that match, newest first, as message results; an empty query
    /// lists every message of the kind.
    func search(_ query: String, kind: SharedTab) async -> SearchResults? {
        guard let client else { return nil }
        return SearchResults(rooms: [], contacts: [], messages: await client.searchKind(query: query, kind: kind.core))
    }

    /// The matches of one room, oldest first.
    func search(_ query: String, in roomId: String) async -> [SearchHit] {
        (try? await client?.searchRoom(roomId: roomId, query: query)) ?? []
    }

    /// The message to show for a day of a room, or nil when the room holds none.
    func messageNear(_ date: Date, in roomId: String) async -> String? {
        let ms = UInt64(max(date.timeIntervalSince1970, 0) * 1000)
        return try? await client?.messageNear(roomId: roomId, atMs: ms) ?? nil
    }

    /// Runs one change, then reads the rooms and lists again; a refusal shows in the notice.
    private func organize(_ change: (BuccanetClient) async throws -> Void) async {
        guard let client else { return }
        do {
            try await change(client)
        } catch {
            notice = ErrorWording.message(for: error)
        }
        await refreshRooms()
        lists = await client.lists()
    }
}
