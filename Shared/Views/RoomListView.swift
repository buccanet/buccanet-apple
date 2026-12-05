import SwiftUI

struct RoomListView: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    @State private var sheet: Sheet?

    private enum Sheet: String, Identifiable {
        /// Each raw value is the accessibility identifier of the bar button that opens it.
        case newRoom = "new-room", join, contacts, devices, profile
        var id: String { rawValue }
    }

    var body: some View {
        @Bindable var session = session
        NavigationSplitView {
            List(selection: $session.selectedRoom) {
                sections
            }
            .themedList()
            .overlay { if isEmpty { NoRooms() } }
            // With a room open, the conversation shows the note above its composer.
            .overlay(alignment: .bottom) { if session.selectedRoom == nil { NoticeToast() } }
            .themedTitle("Buccanet", large: true)
            // Wide enough for the room names and the four toolbar actions, which macOS otherwise folds into a menu.
            .navigationSplitViewColumnWidth(min: 340, ideal: 360, max: 440)
            .toolbar { toolbar }
        } detail: {
            if let selection = session.selectedRoom, let room = session.rooms.first(where: { $0.roomId == selection }) {
                ConversationView(room: room)
            } else {
                ContentUnavailableView("Pick a room", systemImage: "bubble.left.and.text.bubble.right")
                    .foregroundStyle(theme.palette.muted)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(theme.palette.ground)
            }
        }
        // The notice shows on the sheet over the list, so it shows once.
        .environment(\.noticeCovered, sheet != nil)
        .sheet(item: $sheet) { presented in sheetView(presented).themed() }
        .onChange(of: session.request) {
            if let request = session.request { sheet = Self.sheet(for: request) }
            session.request = nil
        }
    }

    @ViewBuilder
    private func sheetView(_ presented: Sheet) -> some View {
        switch presented {
        case .newRoom: NewRoomView { roomId in session.selectedRoom = roomId }
        case .join: JoinView()
        case .contacts: ContactsView()
        case .devices: DevicesView()
        case .profile: ProfileView()
        }
    }

    /// The sheet a request from outside the view tree, such as the Mac menu bar, opens.
    private static func sheet(for request: Session.SheetRequest) -> Sheet {
        switch request {
        case .newRoom: .newRoom
        case .join: .join
        case .contacts: .contacts
        case .devices: .devices
        case .profile: .profile
        }
    }

    private var isEmpty: Bool {
        session.rooms.isEmpty && session.invitations.isEmpty && session.pending.isEmpty
    }

    @ViewBuilder
    private var sections: some View {
        let joins = session.pending.filter { $0.code == nil }
        ForEach(session.waitingDevices, id: \.requestId) { request in
            WaitingDeviceRow(request: request) { sheet = .devices }.themedRows()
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
        InvitationsSection()
        let others = !joins.isEmpty || !session.invitations.isEmpty || !session.waitingDevices.isEmpty
        Section {
            ForEach(session.rooms, id: \.roomId) { room in
                NavigationLink(value: room.roomId) { RoomRow(room: room) }
            }
        } header: {
            if others && !session.rooms.isEmpty { SectionTitle("Chats") }
        }
        .themedRows()
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        #if os(iOS)
        // Profile holds the appearance on the iPhone, which leaves the bar room for the title.
        ToolbarItem(placement: .topBarLeading) { ProfileButton { sheet = .profile } }
        #else
        // The face stands alone at the head of the sidebar, without the glass capsule of a bar button.
        if #available(macOS 26, *) {
            ToolbarItem(placement: .navigation) { ProfileButton { sheet = .profile } }.sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .navigation) { ProfileButton { sheet = .profile } }
        }
        #endif
        ToolbarItem { barButton("Contacts", "person.crop.circle", .contacts) }
        ToolbarItem { barButton("Devices", "laptopcomputer.and.iphone", .devices) }
        ToolbarItem { barButton("Join", "link", .join) }
        ToolbarItem { barButton("New room", "square.and.pencil", .newRoom) }
    }

    /// A bar button drawn as an outline: the bar would otherwise fill the screens of the devices symbol.
    private func barButton(_ title: String, _ symbol: String, _ opens: Sheet) -> some View {
        Button { sheet = opens } label: {
            Label { Text(title) } icon: { OutlineSymbol(name: symbol) }
        }
        .accessibilityIdentifier(opens.rawValue)
    }

    private func roomName(_ roomId: String) -> String {
        session.rooms.first { $0.roomId == roomId }.flatMap(session.displayName) ?? "your room"
    }
}

private struct NoRooms: View {
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 10) {
            Text("No chats yet").font(theme.font(.title3, .semibold)).foregroundStyle(theme.palette.ink)
            Text("Create a room with New room, or join one with an invite link.")
                .font(theme.font(.body))
                .foregroundStyle(theme.palette.muted)
        }
        .multilineTextAlignment(.center)
        .padding(32)
    }
}

/// The person's own face in the room list's bar; it opens Profile.
private struct ProfileButton: View {
    @Environment(Session.self) private var session
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            if let face = session.myFace { Avatar(face: face, size: 30) }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Profile")
        .accessibilityIdentifier("profile")
    }
}

/// A symbol drawn in one layer. The bar draws symbols in layers, which fills the screens of the
/// devices symbol; a template image keeps it an outline like the others.
private struct OutlineSymbol: View {
    let name: String

    var body: some View {
        #if os(iOS)
        if let image = UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration.preferringMonochrome()) {
            Image(uiImage: image.withRenderingMode(.alwaysTemplate))
        }
        #else
        Image(systemName: name).symbolRenderingMode(.monochrome)
        #endif
    }
}
