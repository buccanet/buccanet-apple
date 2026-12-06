import SwiftUI

/// One room: the header, the people asking to join, the conversation and the composer. The room
/// is marked read up to its newest message while it is on screen.
struct ConversationView: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    @Environment(\.noticeCovered) private var covered
    let room: RoomInfo
    @State private var draft = ""
    @State private var sheet: Sheet?
    @State private var inviting = false
    /// Texts on their way to the relay, shown at the end of the conversation until it accepts them.
    @State private var outgoing: [Outgoing] = []

    private enum Sheet: Identifiable {
        case people
        case addPeople
        case appearance
        case invite(String)
        case report(ReportTarget)

        var id: String {
            switch self {
            case .people: "people"
            case .addPeople: "add-people"
            case .appearance: "appearance"
            case let .invite(link): link
            case let .report(target): "report:\(target.id)"
            }
        }
    }

    private var title: String { session.displayName(room) ?? "Untitled room" }
    private var waiting: [PendingJoin] { session.pending.filter { $0.roomId == room.roomId } }

    var body: some View {
        let names = ConversationModel.memberNames(room, mine: session.myDevices(in: room), terminal: theme.terminal)
        VStack(spacing: 0) {
            if theme.terminal {
                Rectangle().fill(theme.palette.separator).frame(height: 1)
            } else {
                ConversationTitle(title: title, names: names)
            }
            MessageList(room: room, outgoing: outgoing) { sheet = .report($0) }
                // The cards stay pinned while the messages scroll on under them, and the inset lets
                // the oldest message come fully into view below them.
                .safeAreaInset(edge: .top, spacing: 0) { JoinRequestCards(waiting: waiting) { sheet = .people } }
                .overlay(alignment: .bottom) { NoticeToast() }
            Composer(draft: $draft, prompt: prompt, inviting: inviting, invite: createInvite, send: send)
        }
        .background(theme.palette.ground)
        .navigationTitle(title)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.palette.ground, for: .navigationBar)
        #endif
        .toolbar {
            ConversationHeader(
                room: room, title: title, names: names, theme: theme,
                showPeople: { sheet = .people }, invite: createInvite,
                addPeople: room.peer == nil ? { sheet = .addPeople } : nil, showAppearance: { sheet = .appearance }
            )
        }
        // The notice shows on the sheet over the conversation, so it shows once.
        .environment(\.noticeCovered, covered || sheet != nil)
        .sheet(item: $sheet) { sheetView($0).themed() }
        .task { await session.refreshMessages(room.roomId) }
        .task(id: session.messages[room.roomId]?.last?.seq) { await session.markRead(room.roomId) }
    }

    @ViewBuilder
    private func sheetView(_ presented: Sheet) -> some View {
        switch presented {
        case .people: MembersView(room: room)
        case .addPeople: AddPeopleView(room: room, title: title)
        case .appearance: AppearanceView()
        case let .invite(link): InviteSheet(link: link)
        case let .report(target): ReportSheet(target: target)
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

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        draft = ""
        let pending = Outgoing(text: text)
        outgoing.append(pending)
        Task {
            do {
                try await session.send(text, to: room.roomId)
            } catch {
                session.notice = ErrorWording.message(for: error)
                draft = text
            }
            outgoing.removeAll { $0.id == pending.id }
        }
    }
}
