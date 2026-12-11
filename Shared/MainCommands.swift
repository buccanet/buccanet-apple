#if os(macOS)
import SwiftUI

/// The menus of the Mac app that reach the main window. The Window menu lists it, as App Review asks
/// (Guideline 4), and each File menu item opens it first, so both work after the user has closed it.
struct MainCommands: Commands {
    static let window = "main"

    let session: Session
    @Environment(\.openWindow) private var openWindow
    @FocusedValue(\.findInRoom) private var findInRoom

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Room") { show(.newRoom) }.keyboardShortcut("n")
            Button("Join Room") { show(.join) }.keyboardShortcut("j")
            Divider()
            Button("Contacts") { show(.contacts) }.keyboardShortcut("k")
            Button("Devices") { show(.devices) }.keyboardShortcut("d", modifiers: [.command, .shift])
            Button("Profile") { show(.profile) }
        }
        CommandGroup(after: .textEditing) {
            Button("Find in Chat") { findInRoom?() }
                .keyboardShortcut("f")
                .disabled(findInRoom == nil)
        }
        CommandGroup(before: .windowList) {
            Button("Buccanet") { openWindow(id: Self.window) }.keyboardShortcut("0")
            Divider()
        }
    }

    private func show(_ request: Session.SheetRequest) {
        openWindow(id: Self.window)
        session.request = request
    }
}
#endif
