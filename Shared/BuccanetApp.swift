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
        #if os(iOS)
        WindowGroup { main }
            .commands { KeyboardCommands() }
        #else
        // The Mac app has one window, which the menus open again once the user has closed it
        // (MainCommands); the app keeps running in the meantime (AppDelegate).
        Window("Buccanet", id: MainCommands.window) {
            main.frame(minWidth: 960, minHeight: 600)
        }
        .defaultSize(width: 1180, height: 760)
        .commands {
            MainCommands(session: session)
            KeyboardCommands()
        }
        Settings {
            AppearanceView(showsDone: false)
                .themed()
                .frame(width: 460, height: 300)
        }
        #endif
    }

    private var main: some View {
        RootView()
            .themed()
            .environment(session)
            .task { await session.boot() }
            .onChange(of: phase, initial: true) { session.active = phase == .active }
    }
}
