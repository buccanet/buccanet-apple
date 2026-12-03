import SwiftUI

/// How tall a filled button stands: the iPhone's 44 point touch target, the Mac's control height.
#if os(iOS)
private let buttonHeight: CGFloat = 44
#else
private let buttonHeight: CGFloat = 30
#endif

/// The screen's main action: fresh green with dark ink in Everyday, a phosphor outline written as
/// a bracketed command in Terminal. While busy it shows a spinner and takes no tap.
struct ActionButton: View {
    let title: String
    /// The Terminal wording, when it is shorter than the title.
    var command: String?
    var systemImage: String?
    var busy = false
    var wide = false
    let action: () -> Void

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
    var wide = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ThemedLabel(title: title, command: nil, systemImage: nil, busy: false, wide: wide)
        }
        .buttonStyle(FilledStyle(prominent: false))
        .accessibilityLabel(title)
    }
}

private struct ThemedLabel: View {
    @Environment(\.theme) private var theme
    let title: String
    let command: String?
    let systemImage: String?
    let busy: Bool
    let wide: Bool

    var body: some View {
        HStack(spacing: 8) {
            if busy {
                ProgressView().controlSize(.small)
            } else if let systemImage, !theme.terminal {
                Image(systemName: systemImage)
            }
            Text(theme.terminal ? "[ \(command ?? title.lowercased()) ]" : title)
        }
        .font(theme.font(.body, .semibold))
        .lineLimit(1)
        .frame(maxWidth: wide ? .infinity : nil, minHeight: buttonHeight)
        .padding(.horizontal, 18)
    }
}

private struct FilledStyle: ButtonStyle {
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
        let shape = RoundedRectangle(cornerRadius: theme.terminal ? 4 : buttonHeight / 2)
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
        if theme.terminal { return prominent ? palette.action : palette.ink }
        return prominent ? palette.onAction : palette.ink
    }
}

/// A list section's title, read as a heading; Terminal writes it as a comment.
struct SectionTitle: View {
    @Environment(\.theme) private var theme
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(theme.terminal ? "# \(text.lowercased())" : text)
            .font(theme.font(.subheadline, .semibold))
            .foregroundStyle(theme.palette.muted)
            .textCase(nil)
            .accessibilityAddTraits(.isHeader)
    }
}

/// The lowercase wordmark in the preset's face and green: the system face in Everyday, JetBrains
/// Mono in Terminal.
struct Wordmark: View {
    @Environment(\.theme) private var theme

    var body: some View {
        Text("buccanet")
            .font(theme.font(.title3, .bold))
            .foregroundStyle(theme.palette.tint)
            .accessibilityLabel("Buccanet")
    }
}

/// A failure next to what failed, in the preset's error colour.
struct ErrorText: View {
    @Environment(\.theme) private var theme
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text).font(theme.font(.footnote)).foregroundStyle(theme.palette.error)
    }
}
