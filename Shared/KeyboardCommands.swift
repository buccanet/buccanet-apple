import SwiftUI

/// The keyboard set the desktops share with the web: Command K finds a room, Command F searches
/// the open room, Option Up and Option Down move through the rooms while the composer is empty,
/// and Command Slash lists the shortcuts. They sit in the Mac's menus and in the overlay an iPad
/// shows while Command is held; each acts through what the window in front offers, and stays off
/// while it offers nothing.
struct KeyboardCommands: Commands {
    @FocusedValue(\.findRooms) private var findRooms
    @FocusedValue(\.findInRoom) private var findInRoom
    @FocusedValue(\.stepRoom) private var stepRoom
    @FocusedValue(\.composing) private var composing
    @FocusedValue(\.showShortcuts) private var showShortcuts

    var body: some Commands {
        CommandGroup(after: .textEditing) {
            Button("Find Rooms") { findRooms?() }
                .keyboardShortcut("k")
                .disabled(findRooms == nil)
            Button("Find in Room") { findInRoom?() }
                .keyboardShortcut("f")
                .disabled(findInRoom == nil)
        }
        CommandGroup(after: .sidebar) {
            // A draft or a word being composed keeps the arrows for the text.
            Button("Previous Room") { stepRoom?(-1) }
                .keyboardShortcut(.upArrow, modifiers: .option)
                .disabled(stepRoom == nil || composing == true)
            Button("Next Room") { stepRoom?(1) }
                .keyboardShortcut(.downArrow, modifiers: .option)
                .disabled(stepRoom == nil || composing == true)
        }
        CommandGroup(replacing: .help) {
            Button("Keyboard Shortcuts") { showShortcuts?() }
                .keyboardShortcut("/")
                .disabled(showShortcuts == nil)
        }
    }
}

/// The room a step from the open one reaches, in the list's order; the first or the last room
/// when none is open, and none past either end.
enum RoomStepping {
    static func room(from selected: String?, by step: Int, in rooms: [RoomInfo]) -> String? {
        guard !rooms.isEmpty else { return nil }
        guard let selected, let index = rooms.firstIndex(where: { $0.roomId == selected }) else {
            return step > 0 ? rooms.first?.roomId : rooms.last?.roomId
        }
        let next = index + step
        return rooms.indices.contains(next) ? rooms[next].roomId : nil
    }
}

/// What the window in front offers the keyboard commands.
extension FocusedValues {
    var findRooms: (() -> Void)? {
        get { self[FindRoomsKey.self] }
        set { self[FindRoomsKey.self] = newValue }
    }

    var findInRoom: (() -> Void)? {
        get { self[FindInRoomKey.self] }
        set { self[FindInRoomKey.self] = newValue }
    }

    var stepRoom: ((Int) -> Void)? {
        get { self[StepRoomKey.self] }
        set { self[StepRoomKey.self] = newValue }
    }

    /// The open room's composer holds text, marked text included.
    var composing: Bool? {
        get { self[ComposingKey.self] }
        set { self[ComposingKey.self] = newValue }
    }

    var showShortcuts: (() -> Void)? {
        get { self[ShowShortcutsKey.self] }
        set { self[ShowShortcutsKey.self] = newValue }
    }
}

private struct FindRoomsKey: FocusedValueKey { typealias Value = () -> Void }
private struct FindInRoomKey: FocusedValueKey { typealias Value = () -> Void }
private struct StepRoomKey: FocusedValueKey { typealias Value = (Int) -> Void }
private struct ComposingKey: FocusedValueKey { typealias Value = Bool }
private struct ShowShortcutsKey: FocusedValueKey { typealias Value = () -> Void }
