import SwiftUI

/// Who reacted to a message and with what, with a tab per emoji. It reads the core again whenever
/// the message's reactions change, keeping the tab chosen; a removed reaction leaves the sheet open.
struct ReactionDetailsSheet: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    let message: ChatMessage
    @State private var details: [ReactionDetail] = []
    @State private var filter: String?

    /// The message as the conversation holds it now, so the sheet follows new reactions.
    private var live: ChatMessage {
        session.timelines[message.roomId]?.entries.message(message.id) ?? message
    }

    var body: some View {
        let emoji = live.reactions.map(\.emoji)
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Space.sm) {
                        tab(nil, String(localized: "All \(details.count)"))
                        ForEach(emoji, id: \.self) { glyph in
                            tab(glyph, "\(glyph) \(details.filter { $0.emoji == glyph }.count)")
                        }
                    }
                    .padding(.horizontal, Space.lg)
                    .padding(.vertical, Space.sm)
                }
                GroupedList {
                    Section {
                        ForEach(details.filter { filter == nil || $0.emoji == filter }, id: \.deviceId) { row($0) }
                    }
                    .themedRows()
                }
                .themedList()
            }
            .themedTitle("Reactions")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .task(id: live.reactions) { details = await session.reactions(to: live) }
        .macSheet(width: 420, height: 480)
    }

    private func tab(_ glyph: String?, _ title: String) -> some View {
        let on = filter == glyph
        return Button { filter = glyph } label: {
            Text(verbatim: title)
                .font(theme.level(.secondary, on ? .semibold : nil))
                .foregroundStyle(on ? theme.palette.onAction : theme.palette.ink)
                .padding(.horizontal, Space.md)
                .frame(minHeight: Size.touch - Space.sm)
                .background(on ? theme.palette.action : theme.palette.quietFill, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func row(_ detail: ReactionDetail) -> some View {
        HStack(spacing: Space.md) {
            Text(verbatim: detail.own ? String(localized: "\(detail.name) (you)") : detail.name)
                .font(theme.level(.body))
                .foregroundStyle(theme.palette.ink)
            Spacer()
            Text(verbatim: detail.emoji).font(.title2)
            if detail.own {
                Button("Remove") { Task { await session.react(detail.emoji, to: live) } }
                    .buttonStyle(.borderless)
                    .accessibilityIdentifier("reaction-remove")
            }
        }
        .accessibilityIdentifier("reaction-row")
    }
}

/// Every emoji by category, with a search by name. Closing it chooses nothing.
struct EmojiPicker: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    let choose: (String) -> Void
    @State private var query = ""
    @State private var recent = RecentEmoji.ranked(RecentEmoji.stored)

    private let columns = [GridItem(.adaptive(minimum: Size.touch), spacing: Space.xs)]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, alignment: .leading, spacing: Space.xs, pinnedViews: .sectionHeaders) {
                    if query.isEmpty {
                        if !recent.isEmpty {
                            Section { cells(recent.map { EmojiCatalog.Emoji(glyph: $0, name: $0) }, in: "recent") } header: {
                                header(title: "Recent", symbol: "clock")
                            }
                        }
                        ForEach(EmojiCatalog.categories) { category in
                            Section { cells(category.emoji, in: category.id) } header: { header(title: category.title, symbol: category.symbol) }
                        }
                    } else {
                        cells(EmojiCatalog.search(query))
                    }
                }
                .padding(.horizontal, Space.md)
            }
            .searchable(text: $query, prompt: Text("Search emoji"))
            .background(theme.palette.ground)
            .themedTitle("Reactions")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
        .macSheet(width: 440, height: 520)
    }

    private func cells(_ emoji: [EmojiCatalog.Emoji], in section: String = "found") -> some View {
        ForEach(emoji.map { (cell: EmojiCell(section: section, glyph: $0.glyph), item: $0) }, id: \.cell.id) { entry in
            let item = entry.item
            Button {
                choose(item.glyph)
                dismiss()
            } label: {
                Text(verbatim: item.glyph).font(.system(size: 30)).frame(width: Size.touch, height: Size.touch)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.name)
        }
    }

    private func header(title: LocalizedStringResource, symbol: String) -> some View {
        Label { Text(title) } icon: { Image(systemName: symbol) }
            .font(theme.level(.meta, .semibold))
            .foregroundStyle(theme.palette.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, Space.sm)
            .background(theme.palette.ground)
    }
}
