import SwiftUI

/// The app's main places. On the iPhone a tab bar holds Rooms, Contacts and Settings, each keeping
/// its own scroll and search while another shows; opening a room from anywhere shows Rooms. The
/// Mac keeps its sidebar, with Contacts and Settings in the menu bar and the window's toolbar.
struct MainTabs: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    @State private var tab = MainTab.chats

    enum MainTab: Hashable {
        case chats, contacts, settings
    }

    var body: some View {
        #if os(iOS)
        TabView(selection: $tab) {
            // Hidden tabs stay alive; only the tab in front shows the session's note.
            RoomListView()
                .environment(\.noticeCovered, tab != .chats)
                .tabItem { Label("Rooms", systemImage: "bubble.left.and.bubble.right") }
                .tag(MainTab.chats)
            ContactsView()
                .environment(\.noticeCovered, tab != .contacts)
                .tabItem { Label("Contacts", systemImage: "person.crop.circle") }
                .tag(MainTab.contacts)
            ProfileView()
                .environment(\.noticeCovered, tab != .settings)
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(MainTab.settings)
        }
        .tint(theme.palette.tint)
        .onChange(of: session.selectedRoom) { if session.selectedRoom != nil { tab = .chats } }
        #else
        RoomListView()
        #endif
    }
}
