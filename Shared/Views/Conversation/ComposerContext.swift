import SwiftUI

/// Above the composer: the member picker while the person types a name after `@` in a group, the
/// preview of the draft's first link, then the banner of an edit with Cancel or the quote of the
/// message the next send answers.
struct ComposerContext: View {
    @Environment(ConversationController.self) private var controller
    @Environment(\.theme) private var theme
    let room: RoomInfo

    var body: some View {
        VStack(spacing: 0) {
            if let query = MentionQuery.typed(in: controller.draft), room.peer == nil {
                MentionPicker(room: room, query: query) { controller.draft = MentionQuery.complete(controller.draft, with: $0) }
            }
            if let preview = controller.preview, controller.editing == nil {
                LinkPreviewCard(preview: preview, ink: theme.palette.ink, remove: controller.removePreview)
                    .padding(.horizontal, Space.md)
                    .padding(.top, Space.sm)
            }
            if let editing = controller.editing {
                ContextCard(symbol: "pencil", title: String(localized: "Editing message"), excerpt: editing.text, close: controller.cancelEditing)
                    .accessibilityIdentifier("editing-banner")
            } else if let quote = controller.replyTo {
                ContextCard(symbol: "arrowshape.turn.up.left", title: String(localized: "Replying to \(QuoteText.author(quote))"), excerpt: QuoteText.card(quote)) {
                    controller.dropReply()
                }
                .accessibilityIdentifier("reply-card")
            }
        }
        .animation(Motion.context, value: controller.editing?.id)
        .animation(Motion.context, value: controller.replyTo?.id)
    }
}

/// A card above the composer with a coloured edge, a title, an excerpt and a close button.
private struct ContextCard: View {
    @Environment(\.theme) private var theme
    let symbol: String
    let title: String
    let excerpt: String
    let close: () -> Void

    var body: some View {
        HStack(spacing: Space.md) {
            Rectangle().fill(theme.palette.tint).frame(width: 3)
            Image(systemName: symbol).foregroundStyle(theme.palette.tint)
            VStack(alignment: .leading, spacing: Space.xs / 2) {
                Text(title).font(theme.level(.small, .semibold)).foregroundStyle(theme.palette.tint)
                Text(MessageFormatting.excerpt(excerpt)).font(theme.level(.secondary)).foregroundStyle(theme.palette.muted).lineLimit(2)
            }
            Spacer(minLength: Space.sm)
            Button(action: close) {
                Image(systemName: "xmark.circle.fill")
                    .font(theme.level(.heading))
                    .foregroundStyle(theme.palette.muted)
                    .frame(width: Size.touch, height: Size.touch)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .accessibilityLabel("Cancel")
            .accessibilityIdentifier("context-close")
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.leading, Space.md)
        .background(theme.palette.quietFill)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}

/// The name being typed after `@` at the end of the draft, and the draft with a name put in its place.
enum MentionQuery {
    static func typed(in draft: String) -> String? {
        guard let at = draft.lastIndex(of: "@") else { return nil }
        let before = at == draft.startIndex ? " " : draft[draft.index(before: at)]
        let query = draft[draft.index(after: at)...]
        guard before.isWhitespace || before.isPunctuation, !query.contains(where: \.isNewline), query.count <= 24,
              query.split(separator: " ", omittingEmptySubsequences: false).count <= 2 else { return nil }
        return String(query)
    }

    static func complete(_ draft: String, with name: String) -> String {
        guard let at = draft.lastIndex(of: "@") else { return draft }
        return String(draft[..<at]) + "@" + name + " "
    }
}

/// The members a name typed after `@` can mean, closest first; admins can also name everyone.
private struct MentionPicker: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let room: RoomInfo
    let query: String
    let pick: (String) -> Void

    var body: some View {
        let members = matches
        if !members.isEmpty || everyone {
            ScrollView {
                VStack(spacing: 0) {
                    if everyone {
                        row(Face(id: "everyone", name: "everyone", kind: .human), name: "everyone", detail: String(localized: "Notify everyone in the room"))
                    }
                    ForEach(members, id: \.deviceId) { member in
                        row(Face(member), name: member.name, detail: member.admin ? String(localized: "Admin") : nil)
                    }
                }
            }
            .frame(maxHeight: Size.touch * 4)
            .fixedSize(horizontal: false, vertical: true)
            .background(theme.palette.ground)
            .overlay(alignment: .top) { Rectangle().fill(theme.palette.separator).frame(height: 1) }
        }
    }

    private var matches: [MemberInfo] {
        let mine = session.myDevices(in: room)
        let lowered = query.lowercased()
        return room.members.filter { member in
            !mine.contains(member.deviceId) && (lowered.isEmpty || member.name.lowercased().split(separator: " ").contains { $0.hasPrefix(lowered) }
                || member.name.lowercased().hasPrefix(lowered))
        }
    }

    /// `@everyone` is offered to admins, who alone can name every member.
    private var everyone: Bool {
        room.admin && (query.isEmpty || "everyone".hasPrefix(query.lowercased()) || "all".hasPrefix(query.lowercased()))
    }

    private func row(_ face: Face, name: String, detail: String?) -> some View {
        Button { pick(name) } label: {
            HStack(spacing: Space.md) {
                Avatar(face: face, size: Size.avatarBar)
                Text(verbatim: name).font(theme.level(.body, .semibold)).foregroundStyle(theme.palette.ink)
                if let detail { Text(detail).font(theme.level(.small)).foregroundStyle(theme.palette.muted) }
                Spacer()
            }
            .padding(.horizontal, Space.lg)
            .frame(minHeight: Size.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("mention-\(name)")
    }
}

/// When the reply bar closes by itself.
enum ReplyBar {
    /// A send from the room's own controls answered the quote; the count appearing as the room's
    /// messages load is no send.
    static func sendAnswered(old: Int?, new: Int?) -> Bool {
        guard let old, let new else { return false }
        return new > old
    }
}
