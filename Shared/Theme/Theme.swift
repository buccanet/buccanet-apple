import SwiftUI

/// The looks a person can pick under Appearance, kept across launches.
enum Preset: String, CaseIterable, Identifiable {
    case everyday
    case terminal

    static let storageKey = "appearance.preset"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .everyday: String(localized: "Everyday")
        case .terminal: String(localized: "Terminal")
        }
    }

    var summary: String {
        switch self {
        case .everyday: String(localized: "Light or dark like the rest of your device. Your messages are green and AI agents are blue.")
        case .terminal: String(localized: "One monospace font on a dark screen. Messages read as timed lines with handles.")
        }
    }
}

/// The preset and palette of the screen being drawn, with its fonts.
struct Theme {
    let preset: Preset
    let palette: Palette

    var terminal: Bool { preset == .terminal }

    /// Everyday follows the system's dark setting; Terminal is always dark.
    static func resolve(_ preset: Preset, dark: Bool) -> Theme {
        switch preset {
        case .everyday: Theme(preset: preset, palette: dark ? .everydayDark : .everydayLight)
        case .terminal: Theme(preset: preset, palette: .terminal)
        }
    }

    /// A level of the type scale in the preset's face, with its usual weight or an emphasis.
    func level(_ level: TextLevel, _ weight: Font.Weight? = nil) -> Font {
        font(level.style, weight ?? level.weight)
    }

    /// A text style in the preset's face: the system face in Everyday, JetBrains Mono in Terminal.
    /// Both follow Dynamic Type.
    func font(_ style: Font.TextStyle, _ weight: Font.Weight? = nil) -> Font {
        terminal ? Self.mono(style, weight) : Self.system(style, weight)
    }

    #if os(macOS)
    /// A level of the type scale for an AppKit text view, such as the Mac composer.
    func nsFont(_ level: TextLevel) -> NSFont {
        guard terminal else { return .preferredFont(forTextStyle: level.nsStyle) }
        return NSFont(name: Mono.name(level.weight ?? Mono.defaultWeight(level.style)), size: Mono.size(level.style))
            ?? .monospacedSystemFont(ofSize: Mono.size(level.style), weight: .regular)
    }
    #endif

    /// A size tied to a drawing rather than to reading, such as the initials on an avatar.
    func fixedFont(size: CGFloat, _ weight: Font.Weight) -> Font {
        terminal ? .custom(Mono.name(weight), fixedSize: size) : .system(size: size, weight: weight)
    }

    /// JetBrains Mono at a text style, whatever the preset: the wordmark and links use it.
    static func mono(_ style: Font.TextStyle, _ weight: Font.Weight? = nil) -> Font {
        .custom(Mono.name(weight ?? Mono.defaultWeight(style)), size: Mono.size(style), relativeTo: style)
    }

    private static func system(_ style: Font.TextStyle, _ weight: Font.Weight?) -> Font {
        guard let weight else { return .system(style) }
        return .system(style).weight(weight)
    }
}

/// The type scale: what a text is decides its size and weight. Each level is a Dynamic Type
/// style, so every level follows the person's text size.
enum TextLevel {
    /// The one large line that opens onboarding.
    case display
    /// A screen or conversation title, an empty state's heading.
    case title
    /// A room's name, a message author's name.
    case heading
    /// Messages and the composer.
    case body
    /// A room's preview, member names, explanations under a heading.
    case secondary
    /// Times in the room list, day separators, status lines.
    case meta
    /// The time and ticks inside a bubble, badges.
    case small

    var style: Font.TextStyle {
        switch self {
        case .display: .largeTitle
        case .title: .title3
        case .heading: .headline
        case .body: .body
        case .secondary: .subheadline
        case .meta: .footnote
        case .small: .caption2
        }
    }

    var weight: Font.Weight? {
        self == .title || self == .display ? .bold : nil
    }

    #if os(macOS)
    var nsStyle: NSFont.TextStyle {
        switch self {
        case .display: .largeTitle
        case .title: .title3
        case .heading: .headline
        case .body: .body
        case .secondary: .subheadline
        case .meta: .footnote
        case .small: .caption2
        }
    }
    #endif
}

/// JetBrains Mono, bundled under the SIL Open Font License (Shared/Fonts). The variable file
/// registers its named instances, which the fonts below pick by PostScript name.
private enum Mono {
    static func name(_ weight: Font.Weight) -> String {
        switch weight {
        case .bold, .semibold, .heavy, .black: "JetBrainsMonoRoman-Bold"
        case .medium: "JetBrainsMonoRoman-Medium"
        default: "JetBrainsMono-Regular"
        }
    }

    static func defaultWeight(_ style: Font.TextStyle) -> Font.Weight {
        style == .headline ? .bold : .regular
    }

    /// A step under the system sizes, so a monospaced line keeps its length.
    static func size(_ style: Font.TextStyle) -> CGFloat {
        #if os(macOS)
        return (phoneSize(style) * 0.8).rounded()
        #else
        return phoneSize(style)
        #endif
    }

    private static func phoneSize(_ style: Font.TextStyle) -> CGFloat {
        switch style {
        case .largeTitle: 30
        case .title: 25
        case .title2: 20
        case .title3: 18
        case .headline, .body: 15
        case .callout: 14
        case .subheadline: 13
        case .footnote: 12
        default: 11
        }
    }
}

extension EnvironmentValues {
    @Entry var theme = Theme.resolve(.everyday, dark: false)
}

/// Puts the chosen preset in the environment, with its tint and body font. Every window and
/// sheet root applies it, so a sheet looks like the screen under it.
private struct Themed: ViewModifier {
    @AppStorage(Preset.storageKey) private var preset = Preset.everyday
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let theme = Theme.resolve(preset, dark: scheme == .dark)
        content
            .environment(\.theme, theme)
            .tint(theme.palette.tint)
            .font(theme.font(.body))
            .preferredColorScheme(preset == .terminal ? .dark : nil)
    }
}

/// A navigation title in the preset's face. Terminal sets it inline in JetBrains Mono on the iPhone;
/// the Mac keeps the window's own title.
private struct ThemedTitle: ViewModifier {
    @Environment(\.theme) private var theme
    let title: String
    let large: Bool

    func body(content: Content) -> some View {
        content
            .navigationTitle(title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(large && !theme.terminal ? .large : .inline)
            .toolbar {
                if theme.terminal {
                    ToolbarItem(placement: .principal) {
                        Text(verbatim: title).font(theme.level(.heading)).foregroundStyle(theme.palette.ink).accessibilityAddTraits(.isHeader)
                    }
                }
            }
            #endif
    }
}

/// A list or form on the preset's grounds; Everyday light keeps the system's grouped colours.
/// Terminal on the iPhone draws square rows split by hairlines, as its conversation lines are.
/// A Mac form is grouped like System Settings: its labels take the width they need and its
/// sections are inset cards.
private struct ThemedList: ViewModifier {
    @Environment(\.theme) private var theme

    func body(content: Content) -> some View {
        if let ground = theme.palette.listGround {
            platform(content).scrollContentBackground(.hidden).background(ground)
        } else {
            platform(content)
        }
    }

    @ViewBuilder
    private func platform(_ content: Content) -> some View {
        #if os(iOS)
        if theme.terminal { content.listStyle(.plain) } else { content }
        #else
        content.formStyle(.grouped)
        #endif
    }
}

/// The body of a sheet or of Settings: a list on the iPhone, a form on the Mac, where only a form
/// draws grouped sections. `themedList()` sets its style.
struct GroupedList<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        #if os(macOS)
        Form { content }
        #else
        List { content }
        #endif
    }
}

private struct ThemedRows: ViewModifier {
    @Environment(\.theme) private var theme

    func body(content: Content) -> some View {
        content
            .listRowBackground(rowGround)
            .listRowSeparatorTint(theme.palette.separator)
    }

    /// Terminal rows on the iPhone sit on the list's own ground, between hairlines.
    private var rowGround: Color? {
        #if os(iOS)
        if theme.terminal { return theme.palette.listGround }
        #endif
        return theme.palette.row
    }
}

extension View {
    func themed() -> some View { modifier(Themed()) }

    func themedTitle(_ title: LocalizedStringResource, large: Bool = false) -> some View {
        modifier(ThemedTitle(title: String(localized: title), large: large))
    }

    func themedList() -> some View { modifier(ThemedList()) }

    /// The row colours of a list section.
    func themedRows() -> some View { modifier(ThemedRows()) }

    /// A sheet closes with Escape, as the topmost layer. A Mac sheet opens at a size that shows
    /// its content; a list inside would otherwise shrink it to a few rows. The iPhone sizes its
    /// sheets itself.
    func macSheet(width: CGFloat = 480, height: CGFloat = 560) -> some View {
        modifier(SheetLayer(width: width, height: height))
    }
}

/// Escape closes the sheet; on the Mac the sheet keeps the size its content needs.
private struct SheetLayer: ViewModifier {
    @Environment(\.dismiss) private var dismiss
    let width: CGFloat
    let height: CGFloat

    func body(content: Content) -> some View {
        #if os(macOS)
        content
            .frame(minWidth: width, minHeight: height)
            .onExitCommand { dismiss() }
        #else
        content.onKeyPress(.escape) {
            dismiss()
            return .handled
        }
        #endif
    }
}
