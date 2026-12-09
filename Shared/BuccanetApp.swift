import SwiftUI

@main
struct BuccanetApp: App {
    #if os(iOS)
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    #else
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    #endif
    private var session: Session { delegate.session }
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .themed()
                .environment(session)
                .task { await session.boot() }
                .onChange(of: phase, initial: true) { session.active = phase == .active }
                #if os(macOS)
                .frame(minWidth: 960, minHeight: 600)
                #endif
        }
        #if os(macOS)
        .defaultSize(width: 1180, height: 760)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Room") { session.request = .newRoom }.keyboardShortcut("n")
                Button("Join Room") { session.request = .join }.keyboardShortcut("j")
                Divider()
                Button("Contacts") { session.request = .contacts }.keyboardShortcut("k")
                Button("Devices") { session.request = .devices }.keyboardShortcut("d", modifiers: [.command, .shift])
                Button("Profile") { session.request = .profile }
            }
        }
        #endif
        #if os(macOS)
        Settings {
            AppearanceView(showsDone: false)
                .themed()
                .frame(width: 460, height: 300)
        }
        #endif
    }
}
