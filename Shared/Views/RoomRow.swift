import SwiftUI

/// A room in the list: its face, its name, the newest line and when it came, and the unread count.
struct RoomRow: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let room: RoomInfo

    var body: some View {
        let name = session.displayName(room) ?? "Untitled room"
        let face = face(name)
        let last = session.messages[room.roomId]?.last
        let unread = Int(room.unread)
        HStack(spacing: 14) {
            Avatar(face: face, size: 52)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    HStack(spacing: 6) {
                        Text(name).font(theme.font(.headline)).foregroundStyle(theme.palette.ink).lineLimit(1)
                        if room.members.contains(where: { $0.kind == .agent }) { AiLabel() }
                    }
                    Spacer(minLength: 4)
                    if let last {
                        Text(MessageTime.listTime(last.at, twentyFour: theme.terminal))
                            .font(theme.font(.footnote, unread > 0 ? .semibold : nil))
                            .foregroundStyle(unread > 0 ? theme.palette.tint : theme.palette.muted)
                    }
                }
                HStack(alignment: .top, spacing: 8) {
                    Text(lastLine(last))
                        .font(theme.font(.subheadline))
                        .foregroundStyle(theme.palette.muted)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if unread > 0 { UnreadBadge(count: unread) }
                }
            }
        }
        .padding(.vertical, 4)
    }

    /// Who the row shows: the other person of a direct chat with their photo, from the members once
    /// they joined and from the contacts before; a room shows its own initials.
    private func face(_ name: String) -> Face {
        guard let peer = room.peer else { return Face(id: room.roomId, name: name, kind: .human) }
        if let other = room.members.first(where: { $0.personId == peer }) { return Face(other) }
        if let contact = session.contacts.first(where: { $0.personId == peer }) { return Face(contact) }
        return Face(id: peer, name: name, kind: .human)
    }

    /// Who wrote the newest message and its text, or the members before any.
    private func lastLine(_ last: ChatMessage?) -> String {
        guard let last else { return room.members.count == 1 ? "1 member" : "\(room.members.count) members" }
        if last.own { return "You: \(last.text)" }
        return room.peer == nil ? "\(last.authorName): \(last.text)" : last.text
    }
}

/// The count of messages from others since the person last read the room.
private struct UnreadBadge: View {
    @Environment(\.theme) private var theme
    let count: Int

    var body: some View {
        let label = count > 99 ? "99+" : "\(count)"
        Group {
            if theme.terminal {
                Text("[\(label)]").font(theme.font(.footnote, .bold)).foregroundStyle(theme.palette.action)
            } else {
                Text(label)
                    .font(theme.font(.caption, .bold))
                    .foregroundStyle(theme.palette.onAction)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .frame(minWidth: 22)
                    .background(theme.palette.action, in: Capsule())
            }
        }
        .accessibilityLabel(count == 1 ? "1 unread message" : "\(count) unread messages")
    }
}

/// A device asking to be one of this person's devices; Devices compares its code.
struct WaitingDeviceRow: View {
    @Environment(\.theme) private var theme
    let request: PendingJoin
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: 14) {
                Image(systemName: "laptopcomputer.and.iphone").symbolRenderingMode(.monochrome).foregroundStyle(theme.palette.tint)
                Text("\(request.name) asks to be one of your devices. Open Devices to compare its code.")
                    .font(theme.font(.body))
                    .foregroundStyle(theme.palette.ink)
                    .multilineTextAlignment(.leading)
            }
        }
        .accessibilityIdentifier("device-waiting")
    }
}
