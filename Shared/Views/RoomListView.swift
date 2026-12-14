import SwiftUI

/// The rooms, pinned first then most recently active, beside or before the open conversation. A
/// search field, its kind scopes and filter chips narrow the list without reading the network, and the archive
/// opens in place. The list keeps its scroll position while a room is open, and its times follow
/// the days at midnight. Locked rooms open behind the system's check, which the background resets.
struct RoomListView: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    @Environment(\.scenePhase) private var phase
    /// Another tab is in front on the iPhone, which shows the note itself.
    @Environment(\.noticeCovered) private var covered
    @State private var sheet: Sheet?
    /// The moment the rows' times count from, moved on at each midnight.
    @State private var now = Date.now
    @State private var filter: RoomFilter = .all
    @State private var query = ""
    /// The kind the search keeps to, nil for everything.
    @State private var scope: SharedTab?
    @State private var results: SearchResults?
    @State private var showsArchive = false
    @State private var naming: ListNaming?
    @State private var locks = RoomLocks()
    /// The search field takes the keyboard, from Command K.
    @State private var searching = false
    /// The list shows while no room is open, so a narrow iPad window opens on the rooms and not
    /// on an empty detail.
    @State private var columns = NavigationSplitViewVisibility.all
    /// The window's width, which says whether the list and the room fit side by side.
    @State private var width: CGFloat = 0
    /// Below this width the list covers the room, so an open room hides it.
    private static let sideBySide: CGFloat = 860

    private enum Sheet: String, Identifiable {
        /// Each raw value is the accessibility identifier of the bar button that opens it.
        case newRoom = "new-room", join, contacts, devices, profile, shortcuts
        var id: String { rawValue }
    }

    var body: some View {
        @Bindable var session = session
        NavigationSplitView(columnVisibility: $columns) {
            sidebar(selection: $session.selectedRoom)
        } detail: {
            detail
        }
        .environment(locks)
        // The notice shows on the sheet over the list, so it shows once.
        .environment(\.noticeCovered, covered || sheet != nil || naming != nil)
        .sheet(item: $sheet) { presented in sheetView(presented).themed() }
        .sheet(item: $naming) { ListNameSheet(naming: $0).themed() }
        .onChange(of: session.request) {
            if let request = session.request { sheet = Self.sheet(for: request) }
            session.request = nil
        }
        .onChange(of: session.lists.map(\.id)) { filter = filter.valid(in: session.lists) }
        .onChange(of: phase) { if phase == .background { locks.lockAll() } }
        // With no room open the list shows; an open room hides a list that would cover it.
        .onChange(of: session.selectedRoom) {
            columns = session.selectedRoom == nil ? .all : (width < Self.sideBySide ? .detailOnly : .automatic)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .focusedSceneValue(\.findRooms) { searching = true }
        .focusedSceneValue(\.showShortcuts) { sheet = .shortcuts }
        .focusedSceneValue(\.stepRoom) { step in
            let shown = filter.rooms(session.rooms)
            if let next = RoomStepping.room(from: session.selectedRoom, by: step, in: shown) { session.selectedRoom = next }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in now = .now }
        #if os(macOS)
        .navigationSubtitle(session.connection.label ?? "")
        #endif
    }

    /// The rooms, or the search results while a search runs, with the search field and its kinds.
    private func sidebar(selection: Binding<String?>) -> some View {
        List(selection: selection) {
            content
        }
        .themedList()
        .searchable(text: $query, isPresented: $searching, placement: searchPlacement, prompt: Text("Search"))
        #if os(iOS)
        .searchScopes($scope, activation: .onSearchPresentation) { SearchKindTags() }
        #endif
        .task(id: SearchRequest(query: query, scope: scope)) { await search() }
        #if os(iOS)
        .safeAreaInset(edge: .top, spacing: 0) { VStack(spacing: 0) { ConnectionLine(); LostTextsBanner(); MiniPlayerBar() } }
        #else
        .safeAreaInset(edge: .top, spacing: 0) { VStack(spacing: 0) { LostTextsBanner(); MiniPlayerBar() } }
        #endif
        .animation(Motion.context, value: session.rooms.map(\.roomId))
        .animation(Motion.context, value: filter)
        // With a room open, the conversation shows the note above its composer.
        .overlay(alignment: .bottom) { if session.selectedRoom == nil { NoticeToast() } }
        .themedTitle(LocalizedStringResource("Buccanet", comment: "The app's name, the same in every language."), large: true)
        // Wide enough for the room names and the four toolbar actions, which macOS otherwise folds into a menu.
        .navigationSplitViewColumnWidth(min: 340, ideal: 360, max: 440)
        .toolbar { toolbar }
    }

    @ViewBuilder
    private var content: some View {
        // A row of the list, so its text scrolls at the largest text sizes.
        if isEmpty {
            NoRooms().frame(maxWidth: .infinity).listRowBackground(Color.clear).listRowSeparator(.hidden)
        }
        #if os(macOS)
        // The Mac's scope bar would sit in the window's toolbar, over the conversation; the kinds
        // show at the head of the sidebar while the search is in use.
        SidebarSearchKinds(scope: $scope)
        #endif
        if SearchRequest(query: query, scope: scope).active {
            SearchResultsView(query: query, scope: scope, results: results)
        } else if showsArchive {
            ArchivedSections(now: now, close: { showsArchive = false }, naming: { naming = $0 })
        } else {
            RoomSections(
                filter: $filter, now: now, openDevices: { sheet = .devices },
                openArchive: { showsArchive = true }, naming: { naming = $0 }
            )
        }
    }

    @ViewBuilder
    private var detail: some View {
        if let selection = session.selectedRoom, let room = session.rooms.first(where: { $0.roomId == selection }) {
            // One view per room, so a draft or a scroll position never follows into the next room.
            LockGate(room: room) { ConversationView(room: room) }.id(room.roomId)
        } else {
            ContentUnavailableView("Pick a room", systemImage: "bubble.left.and.text.bubble.right")
                .foregroundStyle(theme.palette.muted)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(theme.palette.ground)
        }
    }

    /// Searches what the device holds once typing pauses; an empty field without a kind drops
    /// the results, and a kind alone lists everything of it.
    private func search() async {
        let request = SearchRequest(query: query, scope: scope)
        guard request.active else { return results = nil }
        try? await Task.sleep(for: SearchResultsView.pause)
        guard !Task.isCancelled else { return }
        let found = if let scope { await session.search(request.words, kind: scope) } else { await session.search(request.words) }
        // A search the person left, or replaced with another, keeps its results to itself.
        guard !Task.isCancelled else { return }
        results = found
    }

    private var searchPlacement: SearchFieldPlacement {
        #if os(iOS)
        .navigationBarDrawer(displayMode: .always)
        #else
        .sidebar
        #endif
    }

    @ViewBuilder
    private func sheetView(_ presented: Sheet) -> some View {
        switch presented {
        case .newRoom: NewGroupView { roomId in session.selectedRoom = roomId }
        case .join: JoinView()
        case .contacts: ContactsView()
        case .devices: DevicesView()
        case .profile: ProfileView()
        case .shortcuts: KeyboardShortcutsSheet()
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
        session.rooms.isEmpty && session.invitations.isEmpty && session.pending.isEmpty && session.waitingJoins.isEmpty
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        #if os(iOS)
        // Contacts and Settings are tabs on the iPhone; New chat stays at the top right, where
        // iOS messaging apps keep it.
        ToolbarItem(placement: .topBarLeading) { barButton("Devices", "laptopcomputer.and.iphone", .devices) }
        ToolbarItem { barButton("Join", "link", .join) }
        ToolbarItem { barButton("New room", "square.and.pencil", .newRoom) }
        #else
        // The face stands alone at the head of the sidebar, without the glass capsule of a bar button.
        if #available(macOS 26, *) {
            ToolbarItem(placement: .navigation) { ProfileButton { sheet = .profile } }.sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .navigation) { ProfileButton { sheet = .profile } }
        }
        ToolbarItem { barButton("Contacts", "person.crop.circle", .contacts) }
        ToolbarItem { barButton("Devices", "laptopcomputer.and.iphone", .devices) }
        ToolbarItem { barButton("Join", "link", .join) }
        ToolbarItem { barButton("New room", "square.and.pencil", .newRoom) }
        #endif
    }

    /// A bar button drawn as an outline: the bar would otherwise fill the screens of the devices symbol.
    private func barButton(_ title: LocalizedStringKey, _ symbol: String, _ opens: Sheet) -> some View {
        Button { sheet = opens } label: {
            Label { Text(title) } icon: { OutlineSymbol(name: symbol) }
        }
        .accessibilityIdentifier(opens.rawValue)
    }
}

private struct NoRooms: View {
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: Space.sm) {
            Text("No rooms yet").font(theme.level(.title)).foregroundStyle(theme.palette.ink)
            Text("Create a room with New room, or join one with an invite link.")
                .font(theme.level(.body))
                .foregroundStyle(theme.palette.muted)
        }
        .multilineTextAlignment(.center)
        .padding(Space.xxl)
    }
}

/// The person's own face in the room list's bar; it opens Profile.
private struct ProfileButton: View {
    @Environment(Session.self) private var session
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            if let face = session.myFace { Avatar(face: face, size: Size.avatarBar) }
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
