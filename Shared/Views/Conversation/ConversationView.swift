import SwiftUI

/// One room: the header, the people asking to join, the conversation and the composer. Each room
/// keeps its own draft: the view is made again for every room, restores what the person started
/// writing there, and hands each change to the core at a measured pace. The room is marked read up
/// to its newest message while that message is in view.
struct ConversationView: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    @Environment(\.noticeCovered) private var covered
    let room: RoomInfo
    @State private var draft: String
    @State private var timeline: Timeline?
    @State private var sheet: Sheet?
    @State private var inviting = false
    @State private var searching = false
    /// The pending hand over of the draft to the core, put off while the person types.
    @State private var draftSaver: Task<Void, Never>?
    /// The last send, which the next one waits for, so rapid sends keep their order.
    @State private var sending: Task<Void, Never>?

    /// How long the draft waits after the last keystroke before the core keeps it.
    private static let draftPause = Duration.milliseconds(400)

    init(room: RoomInfo) {
        self.room = room
        _draft = State(initialValue: room.draft ?? "")
    }

    private enum Sheet: Identifiable {
        case people
        case addPeople
        case appearance
        case wallpaper
        case invite(String)
        case report(ReportTarget)
        case poll
        case event

        var id: String {
            switch self {
            case .people: "people"
            case .addPeople: "add-people"
            case .appearance: "appearance"
            case .wallpaper: "wallpaper"
            case .poll: "poll"
            case .event: "event"
            case let .invite(link): link
            case let .report(target): "report:\(target.id)"
            }
        }
    }

    private var title: String { session.displayName(room) ?? String(localized: "Untitled room") }
    /// The room's wallpaper and bubble colour; Terminal keeps its own screen.
    private var look: RoomLook { theme.terminal ? .plain : RoomLooks.shared.look(room.roomId) }
    private var waiting: [PendingJoin] { session.pending.filter { $0.roomId == room.roomId } }

    var body: some View {
        let subtitle = self.subtitle
        VStack(spacing: 0) {
            if theme.terminal {
                Rectangle().fill(theme.palette.separator).frame(height: 1)
            } else {
                ConversationTitle(title: title, subtitle: subtitle)
            }
            if searching, let timeline {
                RoomSearchBar(room: room, timeline: timeline) { searching = false }
            }
            conversation
            Composer(
                draft: $draft, prompt: prompt, roomId: room.roomId, replyTo: nil,
                compose: { sheet = $0 == .poll ? .poll : .event }, send: send
            )
        }
        .background(theme.palette.ground)
        .environment(\.roomLook, look)
        .modifier(MediaDropTarget(roomId: room.roomId, replyTo: nil))
        .navigationTitle(title)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.palette.ground, for: .navigationBar)
        #endif
        .toolbar {
            ConversationHeader(
                room: room, title: title, subtitle: subtitle, theme: theme,
                showPeople: { sheet = .people }, invite: createInvite,
                addPeople: room.peer == nil ? { sheet = .addPeople } : nil, showAppearance: { sheet = .appearance },
                showWallpaper: { sheet = .wallpaper },
                search: { searching = true }
            )
        }
        // The notice shows on the sheet over the conversation, so it shows once.
        .environment(\.noticeCovered, covered || sheet != nil)
        .sheet(item: $sheet) { sheetView($0).themed() }
        .focusedSceneValue(\.findInRoom) { searching = true }
        .task { await open() }
        .task(id: ReadPoint(timeline)) { await markRead() }
        .onChange(of: draft) { draftChanged() }
        .onDisappear(perform: leave)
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
                JoinRequestCards(waiting: waiting) { sheet = .people }
            }
        }
        .overlay(alignment: .bottom) { NoticeToast() }
        .background(RoomBackdrop(look: look))
    }

    /// Under the title: the link to the relay while it is down, then who types or works, then the members.
    private var subtitle: String {
        if let state = session.connection.label { return state }
        let mine = session.myDevices(in: room)
        let live = ConversationModel.liveMembers(room, session.activity[room.roomId] ?? [], mine: mine)
        if let first = live.first {
            return theme.terminal ? "\(ConversationModel.handle(first.name)) ▶ \(first.command)" : first.status
        }
        return ConversationModel.memberNames(room, mine: mine, terminal: theme.terminal)
    }

    private var actions: MessageCommands {
        MessageCommands(
            report: { sheet = .report($0) },
            retry: { message in Task { await session.retry(message) } },
            discard: { message in Task { await session.discard(message) } }
        )
    }

    @ViewBuilder
    private func sheetView(_ presented: Sheet) -> some View {
        switch presented {
        case .people: MembersView(room: room)
        case .addPeople: AddPeopleView(room: room, title: title)
        case .appearance: AppearanceView()
        case .wallpaper: WallpaperSheet(roomId: room.roomId)
        case let .invite(link): InviteSheet(link: link)
        case let .report(target): ReportSheet(target: target)
        case .poll: PollComposer(room: room)
        case .event: EventComposer(room: room)
        }
    }

    private var prompt: String {
        theme.terminal ? ConversationModel.prompt(me: session.me?.name ?? "me", room: title) : title
    }

    private func createInvite() {
        guard !inviting else { return }
        inviting = true
        Task {
            do { sheet = .invite(try await session.invite(room.roomId)) } catch { session.notice = ErrorWording.message(for: error) }
            inviting = false
        }
    }

    /// The room hears that the person types, and the core keeps the draft once typing pauses.
    private func draftChanged() {
        let text = draft
        let roomId = room.roomId
        session.setTyping(!Composer.isBlank(text), in: roomId)
        draftSaver?.cancel()
        draftSaver = Task {
            try? await Task.sleep(for: Self.draftPause)
            guard !Task.isCancelled else { return }
            await session.setDraft(text, in: roomId)
        }
    }

    /// The field empties at once and the text joins the outbox after the sends before it. A text
    /// the core could not queue comes back to an empty field.
    private func send() {
        let text = draft
        guard !Composer.isBlank(text) else { return }
        draftSaver?.cancel()
        draft = ""
        let previous = sending
        let roomId = room.roomId
        sending = Task {
            await previous?.value
            if await !session.send(text, to: roomId), draft.isEmpty { draft = text }
        }
    }

    /// Leaving the room keeps a draft still waiting for its pause, and stops typing.
    private func leave() {
        if draftSaver != nil {
            draftSaver?.cancel()
            let (text, roomId) = (draft, room.roomId)
            Task { await session.setDraft(text, in: roomId) }
        }
        session.setTyping(false, in: room.roomId)
        if let timeline { session.closeTimeline(timeline) }
    }

    /// Reads the conversation, then moves to the message a quote, a star or a search asked for.
    /// The jump happens before the list shows, so the list opens at the message.
    private func open() async {
        let opened = await session.openTimeline(room)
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
