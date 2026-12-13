import SwiftUI

/// The states a control or a line of feedback can show, read the same way everywhere: the colour
/// and symbol of each come from here, so selected, busy, disabled, error and success never drift
/// apart between screens.
enum ControlState: Equatable {
    case normal, selected, busy, disabled, error, success

    /// The colour the state draws its mark and words in.
    func ink(_ palette: Palette) -> Color {
        switch self {
        case .normal: palette.ink
        case .selected, .success: palette.tint
        case .busy, .disabled: palette.muted
        case .error: palette.error
        }
    }

    /// The colour of a mark that is not chosen, beside the chosen ones.
    func mark(_ palette: Palette) -> Color {
        self == .selected ? palette.tint : palette.outline
    }

    /// The symbol that marks the state, where one does.
    var symbol: String? {
        switch self {
        case .selected: "checkmark.circle.fill"
        case .error: "exclamationmark.circle.fill"
        case .success: "checkmark.circle"
        case .normal, .busy, .disabled: nil
        }
    }

    /// What VoiceOver hears for the state, apart from the control's own name.
    var spoken: String? {
        switch self {
        case .selected: String(localized: "Selected")
        case .busy: String(localized: "In progress")
        case .disabled: String(localized: "Unavailable")
        case .error: String(localized: "Error")
        case .success: String(localized: "Done")
        case .normal: nil
        }
    }

    static func chosen(_ picked: Bool) -> ControlState { picked ? .selected : .normal }
}

/// A line that confirms what just worked, in the success state's colour and symbol.
struct SuccessText: View {
    @Environment(\.theme) private var theme
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Label { Text(verbatim: text) } icon: { Image(systemName: ControlState.success.symbol ?? "") }
            .font(theme.level(.meta))
            .foregroundStyle(ControlState.success.ink(theme.palette))
    }
}
