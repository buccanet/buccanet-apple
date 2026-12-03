import SwiftUI

/// Where the person writes. Everyday: a pill between the invite button and a green send button.
/// Terminal: a prompt that names the person and the room. The + button makes an invite link,
/// since the core sends no attachments.
struct Composer: View {
    @Environment(\.theme) private var theme
    @Binding var draft: String
    /// The room's name in Everyday, the `me@room ›` prompt in Terminal.
    let prompt: String
    let inviting: Bool
    let invite: () -> Void
    let send: () -> Void

    private var empty: Bool { draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            if theme.terminal { Rectangle().fill(theme.palette.separator).frame(height: 1) }
            HStack(alignment: .bottom, spacing: 8) {
                inviteButton
                field
                sendButton
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
        }
        .background(theme.palette.ground)
    }

    private var field: some View {
        let palette = theme.palette
        let shape = RoundedRectangle(cornerRadius: theme.terminal ? 4 : 22, style: .continuous)
        return HStack(alignment: .center, spacing: 6) {
            if theme.terminal {
                Text(prompt).font(theme.font(.body)).foregroundStyle(palette.action).lineLimit(1).fixedSize()
            }
            TextField(theme.terminal ? "" : "Message \(prompt)", text: $draft, axis: .vertical)
                .font(theme.font(.body))
                .foregroundStyle(palette.ink)
                .lineLimit(1...5)
                .textFieldStyle(.plain)
                .accessibilityLabel("Message")
                .accessibilityIdentifier("composer")
                .onSubmit(send)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(minHeight: 44)
        .background(theme.terminal ? Color.clear : palette.quietFill, in: shape)
        .overlay {
            if theme.terminal { shape.strokeBorder(palette.action.opacity(0.7), lineWidth: 1) }
        }
    }

    private var inviteButton: some View {
        Button(action: invite) {
            Group {
                if inviting { ProgressView().controlSize(.small) } else { Image(systemName: "plus") }
            }
            .font(theme.font(.body, .semibold))
            .foregroundStyle(theme.palette.ink)
            .frame(width: 44, height: 44)
            .background(circleFill(theme.palette.quietFill), in: circle)
            .overlay { if theme.terminal { circle.strokeBorder(theme.palette.action, lineWidth: 1) } }
        }
        .buttonStyle(.plain)
        .disabled(inviting)
        .accessibilityLabel("Invite to this room")
        .accessibilityIdentifier("composer-invite")
    }

    private var sendButton: some View {
        let palette = theme.palette
        let ready = !empty
        return Button(action: send) {
            Image(systemName: "paperplane.fill")
                .font(theme.font(.body, .semibold))
                .foregroundStyle(theme.terminal ? (ready ? palette.action : palette.outline) : (ready ? palette.onAction : palette.muted))
                .frame(width: 44, height: 44)
                .background(circleFill(ready ? palette.action : palette.quietFill), in: circle)
                .overlay { if theme.terminal { circle.strokeBorder(ready ? palette.action : palette.separator, lineWidth: 1) } }
        }
        .buttonStyle(.plain)
        .disabled(empty)
        .accessibilityLabel("Send")
        .accessibilityIdentifier("send")
    }

    /// Round in Everyday, square in Terminal.
    private var circle: RoundedRectangle {
        RoundedRectangle(cornerRadius: theme.terminal ? 4 : 22, style: .continuous)
    }

    private func circleFill(_ color: Color) -> Color {
        theme.terminal ? .clear : color
    }
}
