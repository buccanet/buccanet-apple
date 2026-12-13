import SwiftUI

/// One room: the header, the pinned messages and the people asking to join, the conversation and
/// the composer. Each room keeps its own draft and its own state of actions in a controller made
/// again for every room. The room is marked read up to its newest message while that message is
/// in view.
struct ConversationView: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    @Environment(\.noticeCovered) private var covered
    let room: RoomInfo
    @State private var timeline: Timeline?
    @State private var controller: ConversationController
    @State private var inviting = false
    @State private var searching = false

    init(room: RoomInfo) {
        self.room = room
        _controller = State(initialValue: ConversationController(room: room))
    }

    private var title: String { session.displayName(room) ?? String(localized: "Untitled room") }
    /// This room's wallpaper and bubble colour, kept on the device; Terminal keeps its own look.
    private var look: RoomLook { theme.terminal ? .plain : RoomLooks.shared.look(room.roomId) }
    private var waiting: [PendingJoin] { session.pending.filter { $0.roomId == room.roomId } }

    var body: some View {
        @Bindable var controller = controller
        let subtitle = self.subtitle
        VStack(spacing: 0) {
            if theme.terminal {
                Rectangle().fill(theme.palette.separator).frame(height: 1)
            } else if controller.selection == nil {
                // The name and its status line are one target that opens the room's details.
                ConversationTitle(title: title, subtitle: subtitle, disappearing: room.disappearingSecs)
                    .contentShape(Rectangle())
                    .onTapGesture { controller.sheet = .people }
                    .accessibilityAction(named: "Show details") { controller.sheet = .people }
            }
            if searching, let timeline {
                RoomSearchBar(room: room, timeline: timeline) { searching = false }
            }
            conversation
            footer
        }
        .coordinateSpace(.named(MessageFocusOverlay.space))
        .overlay { if let focused = controller.focused { MessageFocusOverlay(focused: focused, room: room) } }
        .background(theme.palette.ground)
        .environment(\.roomLook, look)
        .modifier(MediaDropTarget(roomId: room.roomId, replyTo: controller.replyTo?.id))
        .navigationTitle(title)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        // A room takes the whole screen; the tab bar comes back with the list.
        .toolbar(.hidden, for: .tabBar)
        .toolbarBackground(theme.palette.ground, for: .navigationBar)
        #endif
        .toolbar { toolbar(subtitle) }
        .environment(controller)
        .environment(\.openURL, OpenURLAction { url in
            guard let member = MessageFormatting.member(in: url) else { return .systemAction }
            controller.sheet = .member(member)
            return .handled
        })
        // The notice shows on the sheet over the conversation, so it shows once.
        .environment(\.noticeCovered, covered || controller.sheet != nil)
        .sheet(item: $controller.sheet) { ConversationSheetView(sheet: $0, room: room, title: title).themed().environment(controller) }
        .modifier(ConversationQuestions(controller: controller))
        .focusedSceneValue(\.findInRoom) { searching = true }
        .task { await open() }
        .task(id: ReadPoint(timeline)) { await markRead() }
        .onChange(of: controller.draft) { controller.draftChanged() }
        .onChange(of: session.refusedEdit?.messageId) { takeRefusedEdit() }
        // A photo or a voice message sent from its own controls answers the quote too.
        // Only a send answers the quote: the list loading as the room opens keeps a restored reply.
        .onChange(of: timeline?.sentCount) { old, new in
            if ReplyBar.sendAnswered(old: old, new: new) { controller.replyTo = nil }
        }
        .onChange(of: (session.rooms.first { $0.roomId == room.roomId } ?? room).pinned.isEmpty) { timeline?.holdNewest() }
        .onDisappear(perform: leave)
    }

    @ToolbarContentBuilder
    private func toolbar(_ subtitle: String) -> some ToolbarContent {
        if controller.selection != nil {
            SelectionHeader()
        } else {
            ConversationHeader(
                room: room, title: title, subtitle: subtitle, theme: theme,
                showPeople: { controller.sheet = .people }, invite: createInvite,
                addPeople: room.peer == nil ? { controller.sheet = .addPeople } : nil,
                showAppearance: { controller.sheet = .appearance },
                showWallpaper: { controller.sheet = .wallpaper },
                search: { searching = true },
                leave: { controller.question = .leave(room.roomId) }
            )
        }
    }

    private var conversation: some View {
        Group {
            if let timeline {
                MessageList(room: room, timeline: timeline, actions: actions)
            } else {
                Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        // The cards stay pinned while the messages scroll on under them, and the inset lets the
        // oldest message come fully into view below them.
        .safeAreaInset(edge: .top, spacing: 0) {
            VStack(spacing: 0) {
                #if os(iOS)
                MiniPlayerBar()
                #endif
                StrangerBanner(room: room)
                PinnedBar(room: room) { messageId in Task { await timeline?.jump(to: messageId) } }
                JoinRequestCards(waiting: waiting) { controller.sheet = .people }
            }
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: Space.sm) {
                UndoToast()
                NoticeToast()
            }
        }
        .background(RoomBackdrop(look: look))
    }

    /// Under the conversation: the selection's actions, the reason the person cannot write, or the composer.
    @ViewBuilder
    private var footer: some View {
        if controller.selection != nil {
            SelectionBar()
        } else if !room.mayWrite {
            ReadOnlyFooter()
        } else {
            VStack(spacing: 0) {
                ComposerContext(room: room)
                Composer(
                    draft: $controller.draft, prompt: prompt, roomId: room.roomId, replyTo: controller.replyTo?.id,
                    compose: controller.compose, send: controller.send
                )
            }
        }
    }

    /// Under the title: the link to the relay while it is down, then who types or works, then the members.
    private var subtitle: String {
        if let state = session.connection.label { return state }
        let mine = session.myDevices(in: room)
        let live = ConversationModel.liveMembers(room, session.activity[room.roomId] ?? [], mine: mine)
        if let first = live.first {
            return theme.terminal ? "\(ConversationModel.handle(first.name)) ▶ \(first.command)" : first.status
        }
        if ConversationModel.peerOnline(room, session.activity[room.roomId] ?? [], mine: mine) {
            return theme.terminal ? String(localized: "online") : String(localized: "Online")
        }
        return ConversationModel.memberNames(room, mine: mine, terminal: theme.terminal)
    }

    private var actions: MessageCommands {
        MessageCommands(
            report: { controller.sheet = .report($0) },
            retry: { message in Task { await session.retry(message) } },
            discard: { message in Task { await session.discard(message) } }
        )
    }

    private var prompt: String {
        theme.terminal ? ConversationModel.prompt(me: session.me?.name ?? "me", room: title) : title
    }

    private func createInvite() {
        guard !inviting else { return }
        inviting = true
        Task {
            do { controller.sheet = .invite(try await session.invite(room.roomId)) } catch { session.notice = ErrorWording.message(for: error) }
            inviting = false
        }
    }

    /// An edit the relay refused in this room comes back into the composer.
    private func takeRefusedEdit() {
        guard let refused = session.refusedEdit, refused.roomId == room.roomId else { return }
        session.refusedEdit = nil
        controller.restoreRefusedEdit(messageId: refused.messageId, text: refused.text, message: timeline?.entries.message(refused.messageId))
    }

    private func leave() {
        controller.leave()
        if let timeline { session.closeTimeline(timeline) }
    }

    /// Reads the conversation and moves to the message a quote, a star or a search asked for before
    /// the list shows, so the list opens at the message.
    private func open() async {
        controller.session = session
        let opened = await session.openTimeline(room)
        controller.timeline = opened
        if let target = session.jumpTarget, target.roomId == room.roomId {
            session.jumpTarget = nil
            if await opened?.jump(to: target.messageId) == false {
                session.notice = String(localized: "This message is no longer on this device.")
            }
        }
        timeline = opened
    }

    private func markRead() async {
        guard let timeline, timeline.settled, timeline.atBottom, let newest = timeline.entries.newestSeq else { return }
        await session.markRead(room.roomId, upTo: newest)
    }
}

/// What marking read depends on: whether the list settled with the newest message in view, and
/// which message that is.
private struct ReadPoint: Equatable {
    let atBottom: Bool
    let newest: UInt64?

    @MainActor
    init(_ timeline: Timeline?) {
        atBottom = timeline.map { $0.settled && $0.atBottom } ?? false
        newest = timeline?.entries.newestSeq
    }
}

/// In place of the composer when only admins write in the room.
private struct ReadOnlyFooter: View {
    @Environment(\.theme) private var theme

    var body: some View {
        Text("Only admins can send messages")
            .font(theme.level(.secondary))
            .foregroundStyle(theme.palette.muted)
            .frame(maxWidth: .infinity, minHeight: Size.touch)
            .padding(.vertical, Space.sm)
            .background(theme.palette.ground)
            .overlay(alignment: .top) { Rectangle().fill(theme.palette.separator).frame(height: 1) }
            .accessibilityIdentifier("read-only-footer")
    }
}
