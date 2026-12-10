#if os(macOS)
import SwiftUI

/// The File menu of the Mac app. Each item opens the main window first, so it also works after the
/// user has closed the window.
struct MainCommands: Commands {
    static let window = "main"

    let session: Session
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Room") { show(.newRoom) }.keyboardShortcut("n")
            Button("Join Room") { show(.join) }.keyboardShortcut("j")
            Divider()
            Button("Contacts") { show(.contacts) }.keyboardShortcut("k")
            Button("Devices") { show(.devices) }.keyboardShortcut("d", modifiers: [.command, .shift])
            Button("Profile") { show(.profile) }
        }
    }

    private func show(_ request: Session.SheetRequest) {
        openWindow(id: Self.window)
        session.request = request
    }
}
#endif
