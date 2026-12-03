import SwiftUI

@main
struct BuccanetApp: App {
    @State private var session = Session()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(session)
                .tint(.buccanetSignal)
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
            }
        }
        #endif
    }
}

extension Color {
    /// The one accent of Buccanet; agents get a cool blue, people the signal green.
    static let buccanetSignal = Color(red: 0.62, green: 0.82, blue: 0.10)
    static let buccanetAgent = Color(red: 0.36, green: 0.66, blue: 0.95)
}
