import SwiftUI

/// The note after messages were deleted for the person, with Undo, for a few seconds. It floats
/// above the composer and blocks nothing else.
struct UndoToast: View {
    @Environment(ConversationController.self) private var controller
    @Environment(\.theme) private var theme

    var body: some View {
        Group {
            if let undo = controller.undo {
                let palette = theme.palette
                HStack(spacing: Space.md) {
                    Text(undo.messages.count == 1 ? String(localized: "Message deleted for you") : String(localized: "\(undo.messages.count) messages deleted for you"))
                        .font(theme.level(.secondary, .medium))
                        .foregroundStyle(theme.terminal ? palette.ink : palette.ground)
                    Spacer(minLength: Space.sm)
                    Button("Undo", action: controller.undoDeletion)
                        .font(theme.level(.secondary, .bold))
                        .foregroundStyle(theme.terminal ? palette.action : palette.action)
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("undo-delete")
                }
                .padding(.horizontal, Space.lg)
                .padding(.vertical, Space.md)
                .frame(maxWidth: 520)
                .background(theme.terminal ? palette.ground : palette.ink, in: RoundedRectangle(cornerRadius: theme.terminal ? Radius.terminal : Radius.card))
                .overlay {
                    if theme.terminal { RoundedRectangle(cornerRadius: Radius.terminal).strokeBorder(palette.action, lineWidth: 1) }
                }
                .elevation(.floating, terminal: theme.terminal)
                .padding(.horizontal, Space.lg)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(Motion.context, value: controller.undo)
    }
}
