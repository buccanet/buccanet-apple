import SwiftUI

/// The composer's emoji panel: Recent first, then every category, at the height of a keyboard. A
/// tap adds the emoji at the end of the draft and counts it as used; the system keyboard keeps its
/// own emoji as well.
struct ComposerEmojiPanel: View {
    @Environment(\.theme) private var theme
    @Binding var draft: String
    @State private var recent = RecentEmoji.ranked(RecentEmoji.stored)

    /// About the height of the iPhone's keyboard, so the conversation does not jump.
    static let height: CGFloat = 290
    private let columns = [GridItem(.adaptive(minimum: 40), spacing: Space.xs)]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, alignment: .leading, spacing: Space.xs, pinnedViews: .sectionHeaders) {
                if !recent.isEmpty {
                    Section { cells(recent, in: "recent") } header: { header("Recent") }
                }
                ForEach(EmojiCatalog.categories) { category in
                    Section { cells(category.emoji.map(\.glyph), in: category.id) } header: { header(category.title) }
                }
            }
            .padding(.horizontal, Space.md)
        }
        .frame(height: Self.height)
        .background(theme.palette.ground)
        .accessibilityIdentifier("emoji-panel")
    }

    /// Each cell is named by its section and glyph: an emoji in Recent and in its category is two
    /// cells, and the grid leaves none blank.
    private func cells(_ glyphs: [String], in section: String) -> some View {
        ForEach(glyphs.map { EmojiCell(section: section, glyph: $0) }) { cell in
            let glyph = cell.glyph
            Button {
                draft += glyph
                RecentEmoji.record(glyph)
            } label: {
                Text(verbatim: glyph).font(.system(size: 28)).frame(width: 40, height: 40)
            }
            .buttonStyle(.plain)
        }
    }

    private func header(_ title: LocalizedStringResource) -> some View {
        Text(title)
            .font(theme.level(.meta, .semibold))
            .foregroundStyle(theme.palette.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, Space.xs)
            .background(theme.palette.ground)
    }
}

/// An emoji in one section of a grid: the same emoji in Recent and in its category is two cells.
struct EmojiCell: Identifiable {
    let section: String
    let glyph: String
    var id: String { section + "/" + glyph }
}
