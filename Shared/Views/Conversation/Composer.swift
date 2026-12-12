import SwiftUI

/// What the attachment menu writes besides photos and files.
enum ComposeKind {
    case poll
    case event
    case contact
}

/// Where the person writes. Everyday: a pill between the attachment button and a green send
/// button. Terminal: a prompt that names the person and the room. The + button opens the
/// attachment menu; an empty field shows the microphone in place of Send, and while a voice
/// message is recorded the recording takes the field's place. The field grows with the text up
/// to a few lines, then scrolls. On the iPhone Return starts a new line and the send button
/// sends; on the Mac Return sends and Shift Return starts a new line.
struct Composer: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    @Binding var draft: String
    /// The room's name in Everyday, the `me@room ›` prompt in Terminal.
    let prompt: String
    let roomId: String
    /// The message the next send answers, which attachments answer too.
    let replyTo: String?
    /// Opens the composer of a poll or an event, from the attachment menu.
    let compose: (ComposeKind) -> Void
    let send: () -> Void
    @State private var voice = VoiceRecorder()

    /// The most lines the field shows before it scrolls.
    static let maxLines = 6

    /// Spaces and line breaks alone are no message; the text itself is sent as written.
    static func isBlank(_ text: String) -> Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            if theme.terminal { Rectangle().fill(theme.palette.separator).frame(height: 1) }
            PreparingMediaLine(roomId: roomId)
            HStack(alignment: .bottom, spacing: Space.sm) {
                if voice.active {
                    VoiceRecordingRow(recorder: voice, roomId: roomId, replyTo: replyTo)
                } else {
                    AttachmentButton(compose: compose)
                    field
                }
                if voice.phase == .recording && !voice.locked || !voice.active && Self.isBlank(draft) {
                    VoiceRecordButton(recorder: voice, roomId: roomId, replyTo: replyTo)
                } else if !voice.active {
                    sendButton
                }
            }
            .padding(.horizontal, Space.md)
            .padding(.vertical, Space.sm)
        }
        .background(theme.palette.ground)
        // A voice message left unsent stays as the room's draft and comes back on the next open.
        .onAppear { if let draft = VoiceDrafts.shared.draft(roomId) { voice.restore(draft) } }
        .onDisappear {
            keepVoiceDraft()
            session.setRecording(false, in: roomId)
        }
        // The others see "is recording a voice message…" only while the microphone takes sound.
        .onChange(of: voice.phase == .recording) { _, recording in session.setRecording(recording, in: roomId) }
    }

    private func keepVoiceDraft() {
        guard voice.active, let draft = voice.keepAsDraft() else { return }
        VoiceDrafts.shared.save(roomId, file: draft.file, duration: draft.duration, levels: draft.levels)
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
