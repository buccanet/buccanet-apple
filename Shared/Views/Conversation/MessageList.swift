import SwiftUI

/// The conversation, newest at the bottom: the messages in runs under their day, then the texts
/// still on their way, then the agents at work and the people typing.
struct MessageList: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let room: RoomInfo
    let outgoing: [Outgoing]
    /// Opens the report of a message, which its context menu offers.
    let report: (ReportTarget) -> Void

    private var messages: [ChatMessage] { session.messages[room.roomId] ?? [] }

    var body: some View {
        let rows = ConversationModel.rows(messages)
        let mine = session.myDevices(in: room)
        let activity = session.activity[room.roomId] ?? []
        let readUpTo = ConversationModel.readByOthers(activity, mine: mine)
        let live = ConversationModel.liveMembers(room, activity, mine: mine)
        if rows.isEmpty && outgoing.isEmpty && live.isEmpty {
            EmptyConversation()
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(rows) { row in message(row, readUpTo: readUpTo).id(row.id) }
                        ForEach(outgoing) { sending($0).id($0.id) }
                        ForEach(live) { member in
                            if theme.terminal { TerminalLiveLine(member: member) } else { EverydayLiveLine(member: member) }
                        }
                        Color.clear.frame(height: 1).id(Self.bottom)
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 4)
                    .padding(.bottom, 10)
                }
                .defaultScrollAnchor(.bottom)
                .modifier(StaysAtBottom())
                .scrollDismissesKeyboard(.interactively)
                .task(id: room.roomId) {
                    // Rows of a lazy stack take their height once drawn, so the jump waits one turn.
                    await Task.yield()
                    proxy.scrollTo(Self.bottom, anchor: .bottom)
                }
                .onChange(of: messages.last?.seq) { scrollDown(proxy) }
                .onChange(of: outgoing.count) { scrollDown(proxy) }
                .onChange(of: live.map(\.id)) { scrollDown(proxy) }
            }
        }
    }

    private static let bottom = "bottom"

    private func scrollDown(_ proxy: ScrollViewProxy) {
        withAnimation { proxy.scrollTo(Self.bottom, anchor: .bottom) }
    }

    @ViewBuilder
    private func message(_ row: MessageRow, readUpTo: UInt64) -> some View {
        VStack(spacing: 0) {
            if let day = row.day { DaySeparator(label: MessageTime.dayLabel(day)) }
            Group {
                if theme.terminal {
                    TerminalMessage(row: row, readUpTo: readUpTo, myName: session.me?.name ?? "me")
                } else {
                    EverydayMessage(row: row, readUpTo: readUpTo, face: session.face(of: row.message, in: room))
                }
            }
            .modifier(ReportMenu(target: Reporting.target(row.message, in: room), report: report))
        }
    }

    @ViewBuilder
    private func sending(_ text: Outgoing) -> some View {
        if theme.terminal {
            TerminalSending(text: text.text, myName: session.me?.name ?? "me")
        } else {
            OwnBubble(text: text.text, time: "", delivery: .sending, lastInRun: true).padding(.top, 2)
        }
    }
}

/// Report message in the context menu of a message someone else wrote, as a long press on the
/// iPhone or a secondary click on the Mac opens it.
private struct ReportMenu: ViewModifier {
    let target: ReportTarget?
    let report: (ReportTarget) -> Void

    func body(content: Content) -> some View {
        if let target {
            content.contextMenu {
                Button("Report message", systemImage: "exclamationmark.bubble") { report(target) }
                    .accessibilityIdentifier("report-message-action")
            }
        } else {
            content
        }
    }
}

/// Keeps the newest line in view while the viewport changes size, as when a join card comes or goes.
private struct StaysAtBottom: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 18, macOS 15, *) {
            content.defaultScrollAnchor(.bottom, for: .sizeChanges)
        } else {
            content
        }
    }
}

private struct DaySeparator: View {
    @Environment(\.theme) private var theme
    let label: String

    var body: some View {
        HStack(spacing: 14) {
            Rectangle().fill(theme.palette.separator).frame(height: 1)
            Text(theme.terminal ? label.lowercased() : label)
                .font(theme.font(.footnote, .semibold))
                .foregroundStyle(theme.palette.muted)
                .fixedSize()
                .accessibilityAddTraits(.isHeader)
            Rectangle().fill(theme.palette.separator).frame(height: 1)
        }
        .padding(.top, 18)
        .padding(.bottom, 2)
    }
}

private struct EmptyConversation: View {
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 8) {
            Text("No messages yet").font(theme.font(.headline)).foregroundStyle(theme.palette.ink)
            Text("Write the first one below. The + button makes an invite link for people and agents.")
                .font(theme.font(.subheadline))
                .foregroundStyle(theme.palette.muted)
        }
        .multilineTextAlignment(.center)
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
