import SwiftUI

private let timeColumn: CGFloat = 50

/// Who wrote a Terminal line: me in phosphor green, agents in cyan, everyone else in light grey.
private func ink(_ palette: Palette, own: Bool, kind: DeviceKind) -> Color {
    if own { return palette.action }
    return kind == .agent ? palette.agentInk : palette.ink
}

/// A message in the Terminal preset: a timed line, the handle on the first line of a run, no bubble.
struct TerminalMessage: View {
    @Environment(\.theme) private var theme
    let row: MessageRow
    let readUpTo: UInt64
    let myName: String

    var body: some View {
        let message = row.message
        let color = ink(theme.palette, own: message.own, kind: message.authorKind)
        TimedLine(time: message.shared ? "shared" : MessageTime.clock(message.at, twentyFour: true)) {
            if row.firstInRun {
                HandleLine(name: message.own ? myName : message.authorName, kind: message.authorKind, ink: color, status: status)
            }
            Text(message.text)
                .font(theme.font(.body))
                .italic(message.unreadable)
                .foregroundStyle(message.unreadable ? theme.palette.muted : color)
                .textSelection(.enabled)
        }
        .padding(.top, row.firstInRun ? 14 : 4)
    }

    private var status: String? {
        guard row.message.own else { return nil }
        return row.message.seq <= readUpTo ? "read" : "sent"
    }
}

/// A text the relay has not taken yet.
struct TerminalSending: View {
    @Environment(\.theme) private var theme
    let text: String
    let myName: String

    var body: some View {
        TimedLine(time: "··:··") {
            HandleLine(name: myName, kind: .human, ink: theme.palette.action, status: "sending")
            Text(text).font(theme.font(.body)).foregroundStyle(theme.palette.action)
        }
        .padding(.top, 14)
    }
}

/// An agent at work or someone typing, with the cursor of a running command.
struct TerminalLiveLine: View {
    @Environment(\.theme) private var theme
    let member: LiveMember

    var body: some View {
        let color = ink(theme.palette, own: false, kind: member.kind)
        TimedLine(time: "") {
            HandleLine(name: member.name, kind: member.kind, ink: color, status: nil)
            HStack(spacing: 1) {
                Text("▶ " + (member.working ? "working on it…" : "typing…")).font(theme.font(.body)).foregroundStyle(color)
                Rectangle().fill(color).frame(width: 9, height: 18)
            }
        }
        .padding(.top, 14)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(member.status)
    }
}

private struct TimedLine<Content: View>: View {
    @Environment(\.theme) private var theme
    let time: String
    @ViewBuilder let content: Content

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            Text(time)
                .font(theme.font(.footnote))
                .foregroundStyle(theme.palette.muted)
                .frame(width: timeColumn, alignment: .leading)
                .padding(.top, 2)
            Rectangle().fill(theme.palette.separator).frame(width: 1)
            VStack(alignment: .leading, spacing: 2) { content }
                .padding(.leading, 12)
            Spacer(minLength: 0)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct HandleLine: View {
    @Environment(\.theme) private var theme
    let name: String
    let kind: DeviceKind
    let ink: Color
    let status: String?

    var body: some View {
        var handle = AttributedString(ConversationModel.handle(name))
        handle.font = theme.font(.body, .bold)
        var line = handle
        if kind == .agent { line += AttributedString(" [ai]") }
        if let status {
            var tail = AttributedString("  \(status)")
            tail.foregroundColor = theme.palette.muted
            line += tail
        }
        return Text(line).font(theme.font(.body)).foregroundStyle(ink)
    }
}
