import SwiftUI

/// A room in the list: its face, its name, the newest line or the draft and when the room was
/// last active, the marks of its state, and the unread count or the dot of a room marked unread. `now` moves at midnight so the times follow the days.
struct RoomRow: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let room: RoomInfo
    let now: Date

    var body: some View {
        let name = session.displayName(room) ?? String(localized: "Untitled room")
        let unread = Int(room.unread)
        HStack(spacing: Space.md) {
            Avatar(face: face(name), size: Size.avatarRow)
            VStack(alignment: .leading, spacing: Space.xs / 2) {
                HStack(spacing: Space.sm) {
                    HStack(spacing: Space.xs) {
                        Text(name).font(theme.level(.heading)).foregroundStyle(theme.palette.ink).lineLimit(1)
                        if room.members.contains(where: { $0.kind == .agent }) { AiLabel() }
                    }
                    .layoutPriority(1)
                    Spacer(minLength: Space.xs)
                    if room.lastActivityMs > 0 {
                        Text(MessageTime.listTime(lastActive, twentyFour: theme.terminal, now: now))
                            .font(theme.level(.meta, unread > 0 ? .semibold : nil))
                            .foregroundStyle(unread > 0 ? theme.palette.tint : theme.palette.muted)
                            .fixedSize()
                    }
                }
                HStack(alignment: .top, spacing: Space.sm) {
                    PreviewLine(preview: RoomListPreview.of(room, voiceDraft: VoiceDrafts.shared.durations[room.roomId], me: session.me?.deviceId))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    RoomMarks(room: room)
                    if room.unreadMentions > 0 { MentionBadge() }
                    if unread > 0 {
                        UnreadBadge(count: unread)
                    } else if room.markedUnread {
                        MarkedUnreadDot()
                    }
                }
            }
        }
        .padding(.vertical, Space.xs)
    }

    private var lastActive: Date {
        Date(timeIntervalSince1970: TimeInterval(room.lastActivityMs) / 1000)
    }

    /// Who the row shows: the other person of a direct chat with their photo, from the members once
    /// they joined and from the contacts before; a room shows its own initials.
    private func face(_ name: String) -> Face {
        guard let peer = room.peer else { return Face(id: room.roomId, name: name, kind: .human) }
        if let other = room.members.first(where: { $0.personId == peer }) { return Face(other) }
        if let contact = session.contacts.first(where: { $0.personId == peer }) { return Face(contact) }
        return Face(id: peer, name: name, kind: .human)
    }
}

/// The preview under a room's name: the lead set apart, a draft's lead in the error colour so it
/// never reads as a message sent.
private struct PreviewLine: View {
    @Environment(\.theme) private var theme
    let preview: RoomListPreview

    var body: some View {
        let palette = theme.palette
        var line = Text(verbatim: preview.text).foregroundStyle(palette.muted)
        if let lead = preview.lead {
            let leadInk = preview.draft ? palette.error : (theme.terminal ? palette.action : palette.ink)
            line = Text(verbatim: lead + " ").foregroundStyle(leadInk).fontWeight(preview.draft ? .semibold : nil) + line
        }
        return line
            .font(theme.level(.secondary))
            .lineLimit(2)
            .accessibilityIdentifier(preview.draft ? "room-draft" : "room-preview")
    }
}

/// The quiet marks of a room's state beside its preview: notifications turned down, locked, pinned.
private struct RoomMarks: View {
    @Environment(\.theme) private var theme
    let room: RoomInfo

    var body: some View {
        HStack(spacing: Space.xs) {
            if let muted = NotificationLevels.symbol(room.notifications) {
                Image(systemName: muted).accessibilityLabel(NotificationLevels.label(room.notifications)).accessibilityIdentifier("room-muted")
            }
            if room.locked { Image(systemName: "lock.fill").accessibilityLabel("Locked") }
            if room.pinnedAtMs != nil { Image(systemName: "pin.fill").accessibilityLabel("Pinned").accessibilityIdentifier("room-pinned") }
        }
        .font(theme.level(.meta))
        .foregroundStyle(theme.palette.muted)
    }
}

/// A room the person marked unread to come back to it: a dot where the count would stand.
private struct MarkedUnreadDot: View {
    @Environment(\.theme) private var theme

    var body: some View {
        Circle()
            .fill(theme.palette.action)
            .frame(width: Space.md, height: Space.md)
            .padding(.top, Space.xs)
            .accessibilityLabel("Marked as unread")
            .accessibilityIdentifier("marked-unread")
    }
}

/// The count of messages from others since the person last read the room.
/// Unread messages name the person, name everyone or answer it.
private struct MentionBadge: View {
    @Environment(\.theme) private var theme

    var body: some View {
        Text(verbatim: "@")
            .font(theme.level(.small, .bold))
            .foregroundStyle(theme.palette.onAction)
            .frame(width: Space.xl, height: Space.xl)
            .background(theme.palette.action, in: Circle())
            .accessibilityLabel("You were mentioned")
            .accessibilityIdentifier("mention-badge")
    }
}

private struct UnreadBadge: View {
    @Environment(\.theme) private var theme
    let count: Int

    var body: some View {
        let label = count > 99 ? "99+" : "\(count)"
        Group {
            if theme.terminal {
                Text(verbatim: "[\(label)]").font(theme.level(.meta, .bold)).foregroundStyle(theme.palette.action)
            } else {
                Text(verbatim: label)
                    .font(theme.level(.small, .bold))
                    .foregroundStyle(theme.palette.onAction)
                    .padding(.horizontal, Space.sm)
                    .padding(.vertical, Space.xs / 2)
                    .frame(minWidth: Space.xl)
                    .background(theme.palette.action, in: Capsule())
            }
        }
        .fixedSize()
        .accessibilityLabel(String(localized: "\(count) unread messages"))
    }
}

/// A device asking to be one of this person's devices; Devices compares its code.
struct WaitingDeviceRow: View {
    @Environment(\.theme) private var theme
    let request: PendingJoin
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: Space.md) {
                Image(systemName: "laptopcomputer.and.iphone").symbolRenderingMode(.monochrome).foregroundStyle(theme.palette.tint)
                Text("\(request.name) asks to be one of your devices. Open Devices to compare its code.")
                    .font(theme.level(.body))
                    .foregroundStyle(theme.palette.ink)
                    .multilineTextAlignment(.leading)
            }
        }
        .accessibilityIdentifier("device-waiting")
    }
}
