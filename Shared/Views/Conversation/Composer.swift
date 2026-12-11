import SwiftUI

/// Where the person writes. Everyday: a pill between the invite button and a green send button.
/// Terminal: a prompt that names the person and the room. The + button makes an invite link,
/// since the core sends no attachments. The field grows with the text up to a few lines, then
/// scrolls. On the iPhone Return starts a new line and the send button sends; on the Mac Return
/// sends and Shift Return starts a new line.
/// What the attachment menu writes besides photos and files.
enum ComposeKind {
    case poll
    case event
}

struct Composer: View {
    @Environment(\.theme) private var theme
    @Binding var draft: String
    /// The room's name in Everyday, the `me@room ›` prompt in Terminal.
    let prompt: String
    let inviting: Bool
    let invite: () -> Void
    /// Opens the composer of a poll or an event, from the attachment menu.
    let compose: (ComposeKind) -> Void
    let send: () -> Void

    /// The most lines the field shows before it scrolls.
    static let maxLines = 6

    /// Spaces and line breaks alone are no message; the text itself is sent as written.
    static func isBlank(_ text: String) -> Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            if theme.terminal { Rectangle().fill(theme.palette.separator).frame(height: 1) }
            HStack(alignment: .bottom, spacing: Space.sm) {
                inviteButton
                field
                sendButton
            }
            .padding(.horizontal, Space.md)
            .padding(.vertical, Space.sm)
        }
        .background(theme.palette.ground)
    }

    private var placeholder: String {
        theme.terminal ? "" : String(localized: "Message \(prompt)")
    }

    private var field: some View {
        let palette = theme.palette
        let shape = RoundedRectangle(cornerRadius: theme.terminal ? Radius.terminal : Size.touch / 2, style: .continuous)
        return HStack(alignment: .center, spacing: Space.sm) {
            if theme.terminal {
                Text(prompt).font(theme.level(.body)).foregroundStyle(palette.action).lineLimit(1).fixedSize()
            }
            input
        }
        .padding(.horizontal, Space.lg)
        .padding(.vertical, Space.sm)
        .frame(minHeight: Size.touch)
        .background(theme.terminal ? Color.clear : palette.quietFill, in: shape)
        .overlay {
            if theme.terminal { shape.strokeBorder(palette.action.opacity(0.7), lineWidth: 1) }
        }
    }

    @ViewBuilder
    private var input: some View {
        #if os(macOS)
        MacComposerField(text: $draft, maxLines: Self.maxLines, send: send)
            .overlay(alignment: .topLeading) {
                if draft.isEmpty {
                    Text(placeholder).font(theme.level(.body)).foregroundStyle(theme.palette.muted).lineLimit(1).allowsHitTesting(false)
                }
            }
        #else
        TextField(placeholder, text: $draft, axis: .vertical)
            .font(theme.level(.body))
            .foregroundStyle(theme.palette.ink)
            .lineLimit(1...Self.maxLines)
            .textFieldStyle(.plain)
            .accessibilityLabel("Message")
            .accessibilityIdentifier("composer")
        #endif
    }

    private var inviteButton: some View {
        Button(action: invite) {
            Group {
                if inviting { ProgressView().controlSize(.small) } else { Image(systemName: "plus") }
            }
            .font(theme.level(.body, .semibold))
            .foregroundStyle(theme.palette.ink)
            .frame(width: Size.touch, height: Size.touch)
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
        let ready = !Self.isBlank(draft)
        return Button(action: send) {
            Image(systemName: "paperplane.fill")
                .font(theme.level(.body, .semibold))
                .foregroundStyle(theme.terminal ? (ready ? palette.action : palette.outline) : (ready ? palette.onAction : palette.muted))
                .frame(width: Size.touch, height: Size.touch)
                .background(circleFill(ready ? palette.action : palette.quietFill), in: circle)
                .overlay { if theme.terminal { circle.strokeBorder(ready ? palette.action : palette.separator, lineWidth: 1) } }
                .animation(Motion.micro, value: ready)
        }
        .buttonStyle(.plain)
        .disabled(!ready)
        .accessibilityLabel("Send")
        .accessibilityIdentifier("send")
    }

    /// Round in Everyday, square in Terminal.
    private var circle: RoundedRectangle {
        RoundedRectangle(cornerRadius: theme.terminal ? Radius.terminal : Size.touch / 2, style: .continuous)
    }

    private func circleFill(_ color: Color) -> Color {
        theme.terminal ? .clear : color
    }
}
