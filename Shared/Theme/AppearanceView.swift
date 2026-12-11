import SwiftUI

/// Picks the preset; the whole app changes at once and the choice is kept across launches.
struct AppearanceView: View {
    @Environment(\.dismiss) private var dismiss
    /// The iPhone shows it as a sheet with Done; the Mac shows it in its Settings window.
    var showsDone = true

    var body: some View {
        NavigationStack {
            GroupedList { PresetSection() }
            .themedList()
            .themedTitle("Appearance")
            .toolbar {
                if showsDone {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }.accessibilityIdentifier("appearance-done")
                    }
                }
            }
        }
    }
}

/// The presets to pick from, as Appearance and the iPhone's Profile list them.
struct PresetSection: View {
    @AppStorage(Preset.storageKey) private var preset = Preset.everyday
    var title: LocalizedStringResource?

    var body: some View {
        Section {
            ForEach(Preset.allCases) { option in
                PresetRow(option: option, selected: option == preset) { preset = option }
            }
        } header: {
            if let title { SectionTitle(title) }
        } footer: {
            SectionFooter("Everyday follows the light or dark setting of your device. Terminal stays dark.")
        }
        .themedRows()
    }
}

private struct PresetRow: View {
    @Environment(\.theme) private var theme
    let option: Preset
    let selected: Bool
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            HStack(spacing: Space.md) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(theme.level(.title, .regular))
                    .foregroundStyle(selected ? theme.palette.tint : theme.palette.outline)
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text(option.label).font(theme.level(.heading)).foregroundStyle(theme.palette.ink)
                    Text(option.summary).font(theme.level(.secondary)).foregroundStyle(theme.palette.muted)
                }
                Spacer(minLength: Space.sm)
                PresetSwatch(option: option)
            }
            .padding(.vertical, Space.sm)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
        .accessibilityIdentifier("preset-\(option.rawValue)")
    }
}

/// A thumbnail of the preset: its ground, an agent's line and one of mine.
private struct PresetSwatch: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.theme) private var current
    let option: Preset

    var body: some View {
        let palette = Theme.resolve(option, dark: scheme == .dark).palette
        let terminal = option == .terminal
        let bar = RoundedRectangle(cornerRadius: terminal ? 1 : 6)
        let line: CGFloat = terminal ? 5 : 10
        VStack(alignment: terminal ? .leading : .trailing, spacing: Space.xs) {
            bar.fill(terminal ? palette.agentInk : palette.agentBubble)
                .frame(width: 30, height: line)
                .frame(maxWidth: .infinity, alignment: .leading)
            bar.fill(palette.action).frame(width: 26, height: line)
        }
        .padding(Space.sm)
        .frame(width: 60, height: 46)
        .background(palette.ground, in: RoundedRectangle(cornerRadius: Radius.card))
        .overlay { RoundedRectangle(cornerRadius: Radius.card).strokeBorder(current.palette.separator) }
        .accessibilityHidden(true)
    }
}
