import SwiftUI

/// The keyboard shortcuts, from Help on the Mac or Command Slash anywhere.
struct KeyboardShortcutsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme

    private static let shortcuts: [(keys: String, meaning: LocalizedStringResource)] = [
        ("⌘K", "Find a room"),
        ("⌘F", "Search in the open room"),
        ("⌥↑", "Previous room, while the composer is empty"),
        ("⌥↓", "Next room, while the composer is empty"),
        ("⌘N", "New room"),
        ("⌘/", "Show the shortcuts"),
        ("Esc", "Close what is on top"),
    ]

    var body: some View {
        NavigationStack {
            GroupedList {
                Section {
                    ForEach(Self.shortcuts, id: \.keys) { shortcut in
                        HStack {
                            Text(shortcut.meaning).font(theme.level(.body)).foregroundStyle(theme.palette.ink)
                            Spacer()
                            Text(verbatim: shortcut.keys)
                                .font(theme.level(.body, .semibold).monospaced())
                                .foregroundStyle(theme.palette.muted)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .themedRows()
            }
            .themedList()
            .themedTitle("Keyboard Shortcuts")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .accessibilityIdentifier("keyboard-shortcuts")
        .macSheet(width: 420, height: 420)
    }
}
