import SwiftUI

/// Who an avatar shows: the device or person it stands for, the name, the kind, and the photo id
/// when the member set one.
struct Face {
    let id: String
    let name: String
    let kind: DeviceKind
    var photo: String?
}

extension Face {
    init(_ member: MemberInfo) {
        self.init(id: member.deviceId, name: member.name, kind: member.kind, photo: member.photo)
    }

    /// A contact's agent wears the mark of its first device.
    init(_ contact: Contact) {
        self.init(id: contact.devices.first ?? contact.personId, name: contact.name, kind: contact.kind, photo: contact.photo)
    }

    /// A device asking to join carries no photo, so its card shows initials or the agent mark.
    init(_ request: PendingJoin) {
        self.init(id: request.deviceId, name: request.name, kind: request.kind)
    }

    init(_ invitation: Invitation) {
        self.init(id: invitation.personId, name: invitation.name, kind: invitation.kind)
    }
}

/// People are a photo or initials on a tinted circle; agents are a rounded square with their own
/// mark and, from 32 points in Everyday, an AI badge. Avatars are decoration: the name next to
/// them carries the meaning. A ring in the ground colour separates avatars that overlap.
struct Avatar: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let face: Face
    var size: CGFloat = 40
    var ringed = false

    var body: some View {
        let agent = face.kind == .agent
        let shape = RoundedRectangle(cornerRadius: agent ? agentRadius : size / 2, style: .continuous)
        content
            .frame(width: size, height: size)
            .clipShape(shape)
            .overlay {
                if theme.terminal { shape.strokeBorder(outline, lineWidth: 1) }
            }
            .overlay {
                if ringed { shape.stroke(theme.palette.ground, lineWidth: 2) }
            }
            .overlay(alignment: .bottomTrailing) {
                if agent && size >= 32 && !theme.terminal { AiBadge().offset(x: 4, y: 4) }
            }
            // Square at its size wherever it sits, toolbars included.
            .frame(width: size, height: size)
            .aspectRatio(1, contentMode: .fit)
            .accessibilityElement(children: .ignore)
            .accessibilityHidden(true)
            .task(id: face.photo) {
                if let photo = face.photo { await session.photos.load(photo) }
            }
    }

    @ViewBuilder
    private var content: some View {
        if let photo = face.photo, let image = session.photos.image(photo) {
            Image(decorative: image, scale: 1).resizable().scaledToFill()
        } else if face.kind == .agent {
            AgentMark(identity: AgentIdentity(deviceId: face.id), size: size)
        } else {
            Initials(name: face.name, size: size)
        }
    }

    private var agentRadius: CGFloat { theme.terminal ? 4 : size * 0.3 }

    private var outline: Color {
        face.kind == .agent ? theme.palette.agentHues[AgentIdentity(deviceId: face.id).index].ink : theme.palette.outline
    }

    /// Up to two initials of a name.
    static func initials(_ name: String) -> String {
        name.split(separator: " ").prefix(2).compactMap { $0.first.map(String.init) }.joined().uppercased()
    }
}

private struct Initials: View {
    @Environment(\.theme) private var theme
    let name: String
    let size: CGFloat

    var body: some View {
        let tint = tintFor(name)
        Text(Avatar.initials(name))
            .font(theme.fixedFont(size: size * 0.38, .semibold))
            .foregroundStyle(tint.ink)
            .frame(width: size, height: size)
            .background(tint.fill)
    }

    /// The same name always gets the same tint, on every launch and every device.
    private func tintFor(_ name: String) -> AvatarTint {
        let tints = theme.palette.tints
        let hash = name.unicodeScalars.reduce(UInt32(2_166_136_261)) { ($0 ^ $1.value) &* 16_777_619 }
        return tints[Int(hash % UInt32(tints.count))]
    }
}

/// An agent's own symbol on its own hue.
private struct AgentMark: View {
    @Environment(\.theme) private var theme
    let identity: AgentIdentity
    let size: CGFloat

    var body: some View {
        let hue = theme.palette.agentHues[identity.index]
        Image(systemName: identity.symbol)
            .font(.system(size: size * 0.44, weight: .semibold))
            .symbolRenderingMode(.monochrome)
            .foregroundStyle(hue.ink)
            .frame(width: size, height: size)
            .background(hue.fill)
    }
}

/// The small AI badge on an agent's avatar, ringed in the ground colour so it reads over the face.
private struct AiBadge: View {
    @Environment(\.theme) private var theme

    var body: some View {
        Text("AI")
            .font(theme.fixedFont(size: 11, .bold))
            .foregroundStyle(theme.palette.onAgentBadge)
            .padding(.horizontal, Space.xs)
            .padding(.vertical, 1)
            .background(theme.palette.agentBadge, in: Capsule())
            .overlay { Capsule().stroke(theme.palette.ground, lineWidth: 1.5) }
    }
}

/// The AI label next to an agent's name: a soft chip in Everyday, `[ai]` in Terminal.
struct AiLabel: View {
    @Environment(\.theme) private var theme

    var body: some View {
        if theme.terminal {
            Text("[ai]").font(theme.level(.secondary, .bold)).foregroundStyle(theme.palette.agentInk)
                .accessibilityLabel("AI agent")
        } else {
            Text("AI")
                .font(theme.level(.small, .bold))
                .foregroundStyle(theme.palette.agentInk)
                .padding(.horizontal, Space.sm)
                .padding(.vertical, 1)
                .background(theme.palette.agentBubble, in: Capsule())
                .accessibilityLabel("AI agent")
        }
    }
}

/// A small overlapping row of faces, as the conversation header shows a room's members. Each face
/// sits over the next one, so the first stays whole and an agent's badge is never covered.
struct FaceStack: View {
    let faces: [Face]
    var size: CGFloat = 30
    /// How far each face slides under the one before it; a quarter of the size unless set.
    var overlap: CGFloat?

    var body: some View {
        let shown = Array(faces.prefix(4).enumerated())
        HStack(spacing: -(overlap ?? size / 4)) {
            ForEach(shown, id: \.element.id) { index, face in
                Avatar(face: face, size: size, ringed: true).zIndex(Double(shown.count - index))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityHidden(true)
    }
}
