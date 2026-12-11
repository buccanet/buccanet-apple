import SwiftUI

extension EnvironmentValues {
    /// True on a screen under a sheet: the sheet on top shows the notice, so the screen under it doesn't.
    @Entry var noticeCovered = false
}

extension View {
    /// Puts the session's notice in a bar at the foot of this sheet's screens. The lists inside
    /// scroll their last row and section footer clear of it while it shows.
    func noticeBar() -> some View { modifier(NoticeBar()) }
}

/// What the session tells the person in passing, such as a join request sent or a failure: a note
/// at the foot of the screen, above the composer in a conversation, that a tap or a few seconds
/// put away. Everyday draws a dark rounded note; Terminal a square line under a phosphor outline.
struct NoticeToast: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.noticeCovered) private var covered
    /// The room above the note, for a note in a bar rather than over the screen.
    var top: CGFloat = 0

    var body: some View {
        Group {
            if let notice = session.notice, !covered {
                Button { session.notice = nil } label: { NoticeLabel(text: notice) }
                    .buttonStyle(.plain)
                    .padding(.horizontal, Space.lg)
                    .padding(.top, top)
                    .padding(.bottom, Space.sm)
                    .accessibilityHint("Dismisses the note")
                    .accessibilityIdentifier("notice")
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                    .task(id: notice) {
                        AccessibilityNotification.Announcement(notice).post()
                        try? await Task.sleep(for: .seconds(6))
                        if session.notice == notice { session.notice = nil }
                    }
            }
        }
        .animation(.easeOut(duration: 0.25), value: session.notice)
    }
}

private struct NoticeBar: ViewModifier {
    func body(content: Content) -> some View {
        // A bar lets the list scroll its last section clear of the note, and fades what passes
        // under it, as under a toolbar.
        if #available(iOS 26, macOS 26, *) {
            content.safeAreaBar(edge: .bottom, spacing: 0) { NoticeToast(top: 10) }
        } else {
            content.safeAreaInset(edge: .bottom, spacing: 0) { NoticeToast(top: 10) }
        }
    }
}

private struct NoticeLabel: View {
    @Environment(\.theme) private var theme
    let text: String

    var body: some View {
        let palette = theme.palette
        let shape = RoundedRectangle(cornerRadius: theme.terminal ? 4 : 16, style: .continuous)
        Text(verbatim: theme.terminal ? "> \(text)" : text)
            .font(theme.level(.secondary, .medium))
            .foregroundStyle(theme.terminal ? palette.ink : palette.ground)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: 520, alignment: .leading)
            .padding(.horizontal, Space.lg)
            .padding(.vertical, Space.md)
            .background(theme.terminal ? palette.ground : palette.ink, in: shape)
            .overlay {
                if theme.terminal { shape.strokeBorder(palette.action, lineWidth: 1) }
            }
            .elevation(.floating, terminal: theme.terminal)
    }
}
