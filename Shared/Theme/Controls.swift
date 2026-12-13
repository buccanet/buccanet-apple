import SwiftUI

/// How tall a filled button stands: the iPhone's 44 point touch target, the Mac's control height.
#if os(iOS)
private let buttonHeight: CGFloat = Size.touch
#else
private let buttonHeight: CGFloat = 30
#endif

/// The screen's main action: fresh green with dark ink in Everyday, a phosphor outline written as
/// a bracketed command in Terminal. While busy it shows a spinner and takes no tap. Its titles
/// come from the string catalogue.
struct ActionButton: View {
    let title: String
    /// The Terminal wording, when it is shorter than the title.
    let command: String?
    let systemImage: String?
    let busy: Bool
    let wide: Bool
    let action: () -> Void

    init(
        title: LocalizedStringResource, command: LocalizedStringResource? = nil, systemImage: String? = nil,
        busy: Bool = false, wide: Bool = false, action: @escaping () -> Void
    ) {
        self.title = String(localized: title)
        self.command = command.map { String(localized: $0) }
        self.systemImage = systemImage
        self.busy = busy
        self.wide = wide
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            ThemedLabel(title: title, command: command, systemImage: systemImage, busy: busy, wide: wide)
        }
        .buttonStyle(FilledStyle(prominent: true))
        .disabled(busy)
        .accessibilityLabel(title)
    }
}

/// The quiet companion of an action, such as Not now: a soft grey pill in Everyday, a dim outline in Terminal.
struct QuietButton: View {
    let title: String
    let wide: Bool
    let action: () -> Void

    init(title: LocalizedStringResource, wide: Bool = false, action: @escaping () -> Void) {
        self.title = String(localized: title)
        self.wide = wide
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            ThemedLabel(title: title, wide: wide)
        }
        .buttonStyle(FilledStyle(prominent: false))
        .accessibilityLabel(title)
    }
}

/// The label of a button: its symbol and title in Everyday, a bracketed command in Terminal.
struct ThemedLabel: View {
    @Environment(\.theme) private var theme
    let title: String
    var command: String?
    var systemImage: String?
    var busy = false
    var wide = false

    var body: some View {
        HStack(spacing: Space.sm) {
            if busy {
                ProgressView().controlSize(.small)
            } else if let systemImage, !theme.terminal {
                Image(systemName: systemImage)
            }
            Text(verbatim: theme.terminal ? "[ \(command ?? title.lowercased()) ]" : title)
        }
        .font(theme.level(.body, .semibold))
        .lineLimit(1)
        .frame(maxWidth: wide ? .infinity : nil, minHeight: buttonHeight)
        .padding(.horizontal, Space.lg)
    }
}

/// The filled body of the app's buttons: the green action or the quiet fill in Everyday, an outline in Terminal.
struct FilledStyle: ButtonStyle {
    let prominent: Bool

    func makeBody(configuration: Configuration) -> some View {
        FilledBody(configuration: configuration, prominent: prominent)
    }
}

private struct FilledBody: View {
    @Environment(\.theme) private var theme
    @Environment(\.isEnabled) private var enabled
    let configuration: ButtonStyle.Configuration
    let prominent: Bool

    var body: some View {
        let palette = theme.palette
        let shape = RoundedRectangle(cornerRadius: theme.terminal ? Radius.terminal : buttonHeight / 2)
        configuration.label
            .foregroundStyle(ink)
            .background(theme.terminal ? Color.clear : fill, in: shape)
            .overlay {
                if theme.terminal { shape.strokeBorder(prominent && enabled ? palette.action : palette.outline, lineWidth: 1) }
            }
            .contentShape(shape)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }

    private var fill: Color {
        guard enabled else { return theme.palette.quietFill }
        return prominent ? theme.palette.action : theme.palette.quietFill
    }

    private var ink: Color {
        let palette = theme.palette
        guard enabled else { return palette.muted }
        if configuration.role == .destructive { return palette.error }
        if theme.terminal { return prominent ? palette.action : palette.ink }
        return prominent ? palette.onAction : palette.ink
    }
}

/// An action inside a list row. The iPhone draws it as the tinted text of an iOS list; the Mac
/// draws a push button with the filled body, the action's green when it is the row's main action.
/// While busy a small spinner stands before the title.
struct RowLabel: View {
    let title: String
    let systemImage: String?
    let busy: Bool

    /// Nonisolated, so a label closure that runs off the main actor, as PhotosPicker's does, can make one.
    nonisolated init(_ title: LocalizedStringResource, systemImage: String? = nil, busy: Bool = false) {
        self.title = String(localized: title)
        self.systemImage = systemImage
        self.busy = busy
    }

    var body: some View {
        #if os(macOS)
        ThemedLabel(title: title, systemImage: systemImage, busy: busy)
        #else
        HStack(spacing: Space.sm) {
            if busy { ProgressView().controlSize(.small) }
            if let systemImage, !busy {
                Label { Text(verbatim: title) } icon: { Image(systemName: systemImage) }
            } else {
                Text(verbatim: title)
            }
        }
        #endif
    }
}

private struct RowButton: ViewModifier {
    @Environment(\.theme) private var theme
    @Environment(\.isEnabled) private var enabled
    let prominent: Bool
    /// True when the button shares its row with another, so each keeps its own tap.
    let shared: Bool

    func body(content: Content) -> some View {
        #if os(macOS)
        content.buttonStyle(FilledStyle(prominent: prominent)).frame(maxWidth: shared ? nil : .infinity, alignment: .leading)
        #else
        // Tinted in both presets, as an iOS list draws an action, and muted while it can't act.
        let ink = enabled ? theme.palette.tint : theme.palette.muted
        if shared {
            content.buttonStyle(.borderless).font(theme.level(.body, .semibold)).foregroundStyle(ink)
        } else {
            content.font(theme.level(.body, .semibold)).foregroundStyle(ink)
        }
        #endif
    }
}

extension View {
    /// The look of a button whose label is a `RowLabel`.
    func rowButton(prominent: Bool = false) -> some View { modifier(RowButton(prominent: prominent, shared: false)) }

    /// The look of a `RowLabel` button that sits beside others in one row, such as Copy and Share.
    func sharedRowButton(prominent: Bool = false) -> some View { modifier(RowButton(prominent: prominent, shared: true)) }
}

/// A list section's title, read as a heading; Terminal writes it as a comment.
struct SectionTitle: View {
    @Environment(\.theme) private var theme
    let text: String

    init(_ text: LocalizedStringResource) {
        self.text = String(localized: text)
    }

    var body: some View {
        Text(verbatim: theme.terminal ? "# \(text.lowercased())" : text)
            .font(theme.level(.secondary, .semibold))
            .foregroundStyle(theme.palette.muted)
            .textCase(nil)
            .accessibilityAddTraits(.isHeader)
    }
}

/// The note under a list section. On the Mac it wraps to every line it needs, where a form would
/// cut it to one; the iPhone wraps it by itself.
struct SectionFooter: View {
    @Environment(\.theme) private var theme
    let text: String

    init(_ text: LocalizedStringResource) {
        self.text = String(localized: text)
    }

    /// A note the app already worded, such as one that depends on the device.
    init(verbatim text: String) {
        self.text = text
    }

    var body: some View {
        Text(verbatim: text)
            .font(theme.level(.meta))
            .foregroundStyle(theme.palette.muted)
            #if os(macOS)
            .fixedSize(horizontal: false, vertical: true)
            #endif
    }
}

/// The lowercase wordmark in the preset's face and green: the system face in Everyday, JetBrains
/// Mono in Terminal.
struct Wordmark: View {
    @Environment(\.theme) private var theme

    var body: some View {
        Text(verbatim: "buccanet")
            .font(theme.level(.title))
            .foregroundStyle(theme.palette.tint)
            .accessibilityLabel("Buccanet")
    }
}

/// A failure next to what failed, in the preset's error colour.
struct ErrorText: View {
    @Environment(\.theme) private var theme
    let text: String

    /// A failure the app already words, such as one from `ErrorWording`.
    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(verbatim: text).font(theme.level(.meta)).foregroundStyle(ControlState.error.ink(theme.palette))
    }
}

/// The state of a row a tap picks: a check circle in the tint, an empty circle when off, and in
/// Terminal `[x]` and `[ ]`.
struct SelectionMark: View {
    @Environment(\.theme) private var theme
    let picked: Bool

    var body: some View {
        if theme.terminal {
            Text(verbatim: picked ? "[x]" : "[ ]")
                .font(theme.level(.body, .bold))
                .foregroundStyle(picked ? theme.palette.action : theme.palette.outline)
        } else {
            let state = ControlState.chosen(picked)
            Image(systemName: state.symbol ?? "circle")
                .font(theme.level(.title, .regular))
                .foregroundStyle(state.mark(theme.palette))
        }
    }
}
