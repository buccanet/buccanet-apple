import SwiftUI

/// The conversation, newest at the bottom: the messages in runs under their day, the outbox after
/// them. It opens at the first unread message when there is one and at the newest otherwise, reads
/// older pages as the person nears the top, follows new messages only while the newest is in view,
/// and offers a jump back down with a count of what came meanwhile.
struct MessageList: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let room: RoomInfo
    let timeline: Timeline
    let actions: MessageCommands
    @State private var viewport: CGFloat = 0
    /// The conversation's width, which bounds how wide a bubble grows.
    @State private var width: CGFloat = 0

    private static let bottom = "bottom"

    /// The room as the session holds it now, for its unread mentions.
    private var live: RoomInfo { session.rooms.first { $0.roomId == room.roomId } ?? room }
    /// How close to the newest message still counts as reading it.
    private static let bottomSlack: CGFloat = 80

    var body: some View {
        let rows = ConversationModel.rows(timeline.messages, unreadFrom: timeline.unreadFrom)
        if rows.isEmpty {
            EmptyConversation(direct: room.peer != nil)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 0) {
                        olderEdge
                        LazyVStack(spacing: 0) {
                            ForEach(rows) { line($0).id($0.id).transition(MessageInsertion.transition(reduced: Motion.reduced)) }
                        }
                        .animation(MessageInsertion.animation(reduced: Motion.reduced), value: rows.last?.id)
                        newestEdge.id(Self.bottom)
                    }
                    .padding(.horizontal, Space.md)
                    .padding(.bottom, Space.md)
                }
                .defaultScrollAnchor(.bottom)
                .modifier(KeepsReadingPoint(bottom: timeline.atBottom || timeline.nearOldest) { scrollDown(proxy) })
                .scrollDismissesKeyboard(.interactively)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { viewport = $0 }
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                .environment(\.bubbleMaxWidth, BubbleWidth.most(in: width))
                .overlay(alignment: .bottomTrailing) { jumps(proxy) }
                .task { await openAtUnread(proxy) }
                // A page that leaves the oldest message within reach reads the one before it too.
                .task(id: timeline.entries.oldestSeq) { if timeline.nearOldest { await timeline.loadOlder() } }
                .onChange(of: rows.last?.id) { if timeline.atBottom { scrollDown(proxy) } }
                // The sent text's row lays out first, so the list goes down to it and not above it.
                .onChange(of: timeline.sentCount) { Task { await Task.yield(); scrollDown(proxy) } }
                .onChange(of: timeline.returnCount) { scrollDown(proxy) }
                .onChange(of: timeline.focus) {
                    guard let focus = timeline.focus else { return }
                    withAnimation(Motion.context) { proxy.scrollTo(focus.messageId, anchor: .center) }
                }
                // A light tap confirms a send on the iPhone; the Mac has no such feedback.
                .sensoryFeedback(.impact(weight: .light), trigger: timeline.sentCount)
            }
        }
    }

    /// The buttons over the list: to the first unread mention, and to the newest message.
    private func jumps(_ proxy: ScrollViewProxy) -> some View {
        VStack(spacing: Space.sm) {
            if let mention = live.firstUnreadMention, live.unreadMentions > 0 {
                JumpToMention(count: live.unreadMentions) { Task { await timeline.jump(to: mention) } }
            }
            JumpToLatest(count: timeline.newWhileAway, visible: !timeline.atBottom || timeline.detached) { goDown(proxy) }
        }
    }

    /// Above the oldest message held: a spinner while the page before loads. Coming within a
    /// screen of it reads that page.
    private var olderEdge: some View {
        let reach = viewport
        return Group {
            if timeline.moreBefore {
                ProgressView().controlSize(.small).padding(Space.md)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 1)
        .onGeometryChange(for: Bool.self) { $0.frame(in: .scrollView).minY > -reach } action: { near in
            timeline.nearOldest = near
            if near { Task { await timeline.loadOlder() } }
        }
    }

    /// Under the newest message: whether it is in view decides whether new messages pull the
    /// conversation down.
    private var newestEdge: some View {
        let limit = viewport + Self.bottomSlack
        return Color.clear
            .frame(height: 1)
            .onGeometryChange(for: Bool.self) { $0.frame(in: .scrollView).minY <= limit } action: { inView in
                if timeline.atBottom != inView { timeline.atBottom = inView }
            }
    }

    /// The jump button: back to the newest messages, read again first after a jump far back.
    private func goDown(_ proxy: ScrollViewProxy) {
        if timeline.detached {
            Task { await timeline.returnToLatest() }
        } else {
            scrollDown(proxy)
        }
    }

    private func scrollDown(_ proxy: ScrollViewProxy) {
        withAnimation(Motion.context) { proxy.scrollTo(Self.bottom, anchor: .bottom) }
    }

    /// The list opens at the bottom; at a message a search or a star asked for; with unread
    /// messages at the first of them, once the lazy rows above it have taken their heights.
    private func openAtUnread(_ proxy: ScrollViewProxy) async {
        await Task.yield()
        if let focus = timeline.focus {
            proxy.scrollTo(focus.messageId, anchor: .center)
        } else if let unread = timeline.unreadFrom {
            proxy.scrollTo(unread, anchor: .top)
        }
        await Task.yield()
        timeline.settled = true
    }

    @ViewBuilder
    private func line(_ row: MessageRow) -> some View {
        VStack(spacing: 0) {
            if let day = row.day { DaySeparator(label: MessageTime.dayLabel(day)) }
            if row.unreadStart { UnreadSeparator() }
            if let event = row.message.system {
                SystemLine(event: event)
            } else {
                message(row)
            }
        }
        .background(
            theme.palette.tint.opacity(timeline.highlighted == row.id ? 0.16 : 0),
            in: RoundedRectangle(cornerRadius: theme.terminal ? Radius.terminal : Radius.tail)
        )
        .animation(Motion.context, value: timeline.highlighted == row.id)
    }

    @ViewBuilder
    private func message(_ row: MessageRow) -> some View {
        let menu = MessageMenu(message: row.message, report: Reporting.target(row.message, in: room), actions: actions)
        if theme.terminal {
            TerminalMessage(row: row, myName: session.me?.name ?? "me", actions: actions).modifier(menu)
        } else {
            // The bubble alone takes the message's gestures, so a tap on the author's face or name
            // opens the author.
            EverydayMessage(row: row, face: session.face(of: row.message, in: room), actions: actions, menu: menu)
        }
    }
}

/// Where the list holds still when its content or viewport changes size. At the newest message it
/// holds the bottom, so new messages, the keyboard or a join card keep the newest line in view.
/// Near the oldest message it holds the bottom too, so an older page coming in above leaves the
/// rows on screen where they are. Elsewhere in the history it holds the top, so a message arriving
/// below moves nothing. iOS 18 and macOS 15 hold it themselves; before them the list goes back to
/// the newest line by hand whenever its height changes while it holds the bottom.
private struct KeepsReadingPoint: ViewModifier {
    let bottom: Bool
    let holdBottom: () -> Void

    func body(content: Content) -> some View {
        if #available(iOS 18, macOS 15, *) {
            content.defaultScrollAnchor(bottom ? .bottom : .top, for: .sizeChanges)
        } else {
            content.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { _ in
                if ReadingPoint.holdsByHand(anchorsItself: false, bottom: bottom) { holdBottom() }
            }
        }
    }
}

/// When the list must go back to its newest line itself after a change of size.
enum ReadingPoint {
    static func holdsByHand(anchorsItself: Bool, bottom: Bool) -> Bool {
        !anchorsItself && bottom
    }
}

/// How a message joins the list: it rises in and fades from below, or shows at once when the
/// person reduces motion.
enum MessageInsertion {
    static func transition(reduced: Bool) -> AnyTransition {
        reduced ? .identity : .opacity.combined(with: .move(edge: .bottom))
    }

    static func animation(reduced: Bool) -> Animation? {
        reduced ? nil : .easeOut(duration: 0.22)
    }
}

private struct DaySeparator: View {
    @Environment(\.theme) private var theme
    @Environment(\.roomLook) private var look
    let label: String

    var body: some View {
        // On a wallpaper the day sits on a plate and the rules give way, so it reads on any ground.
        let lines = look.wallpaperSwatch == nil ? theme.palette.separator : Color.clear
        HStack(spacing: Space.md) {
            Rectangle().fill(lines).frame(height: 1)
            Text(theme.terminal ? label.lowercased() : label)
                .font(theme.level(.meta, .semibold))
                .foregroundStyle(theme.palette.muted)
                .fixedSize()
                .padding(.horizontal, look.wallpaperSwatch == nil ? 0 : Space.md)
                .padding(.vertical, look.wallpaperSwatch == nil ? 0 : Space.xs)
                .wallpaperPlate(look, palette: theme.palette)
                .accessibilityAddTraits(.isHeader)
            Rectangle().fill(lines).frame(height: 1)
        }
        .padding(.top, Space.lg)
        .padding(.bottom, Space.xs)
    }
}

/// Where the messages the person had not read start, as the room opened.
private struct UnreadSeparator: View {
    @Environment(\.theme) private var theme

    var body: some View {
        Text(theme.terminal ? String(localized: "unread messages") : String(localized: "Unread messages"))
            .font(theme.level(.meta, .semibold))
            .foregroundStyle(theme.palette.tint)
            .padding(.vertical, Space.xs)
            .frame(maxWidth: .infinity)
            .background(theme.palette.quietFill, in: RoundedRectangle(cornerRadius: theme.terminal ? Radius.terminal : Radius.tail))
            .padding(.top, Space.md)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("unread-separator")
    }
}

/// A room with no message yet; a room also says where its invite link is, a direct chat has none.
private struct EmptyConversation: View {
    @Environment(\.theme) private var theme
    let direct: Bool

    var body: some View {
        VStack(spacing: Space.sm) {
            Text("No messages yet").font(theme.level(.heading)).foregroundStyle(theme.palette.ink)
            Text(direct ? "Write the first one below." : "Write the first one below. More, at the top, makes an invite link for people and agents.")
                .font(theme.level(.secondary))
                .foregroundStyle(theme.palette.muted)
        }
        .multilineTextAlignment(.center)
        .padding(Space.xxl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
