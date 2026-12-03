import SwiftUI

/// Picks the preset; the whole app changes at once and the choice is kept across launches.
struct AppearanceView: View {
    @Environment(\.dismiss) private var dismiss
    /// The iPhone shows it as a sheet with Done; the Mac shows it in its Settings window.
    var showsDone = true

    var body: some View {
        NavigationStack {
            List { PresetSection() }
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
    @Environment(\.theme) private var theme
    @AppStorage(Preset.storageKey) private var preset = Preset.everyday
    var title: String?

    var body: some View {
        Section {
            ForEach(Preset.allCases) { option in
                PresetRow(option: option, selected: option == preset) { preset = option }
            }
        } header: {
            if let title { SectionTitle(title) }
        } footer: {
            Text("Everyday follows the light or dark setting of your device. Terminal stays dark.")
                .font(theme.font(.footnote))
                .foregroundStyle(theme.palette.muted)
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
            HStack(spacing: 14) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(theme.font(.title3))
                    .foregroundStyle(selected ? theme.palette.tint : theme.palette.outline)
                VStack(alignment: .leading, spacing: 3) {
                    Text(option.label).font(theme.font(.headline)).foregroundStyle(theme.palette.ink)
                    Text(option.summary).font(theme.font(.subheadline)).foregroundStyle(theme.palette.muted)
                }
                Spacer(minLength: 8)
                PresetSwatch(option: option)
            }
            .padding(.vertical, 6)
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
        VStack(alignment: terminal ? .leading : .trailing, spacing: 5) {
            bar.fill(terminal ? palette.agentInk : palette.agentBubble)
                .frame(width: 30, height: line)
                .frame(maxWidth: .infinity, alignment: .leading)
            bar.fill(palette.action).frame(width: 26, height: line)
        }
        .padding(8)
        .frame(width: 60, height: 46)
        .background(palette.ground, in: RoundedRectangle(cornerRadius: 10))
        .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(current.palette.separator) }
        .accessibilityHidden(true)
    }
}
