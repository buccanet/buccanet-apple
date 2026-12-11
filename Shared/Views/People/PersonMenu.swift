import SwiftUI

/// The more button at the end of a person's row, for the actions that ask before they act, such as Block.
struct PersonMenu<Items: View>: View {
    @Environment(\.theme) private var theme
    let identifier: String
    @ViewBuilder let items: Items

    var body: some View {
        Menu { items } label: {
            Image(systemName: "ellipsis.circle")
                .font(theme.level(.body))
                .foregroundStyle(theme.palette.tint)
                #if os(iOS)
                .frame(minWidth: 44, minHeight: 44)
                #endif
                .contentShape(Rectangle())
        }
        .menuIndicator(.hidden)
        #if os(macOS)
        .menuStyle(.borderlessButton)
        .fixedSize()
        #else
        .buttonStyle(.borderless)
        #endif
        .accessibilityLabel("More")
        .accessibilityIdentifier(identifier)
    }
}
