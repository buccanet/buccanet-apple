import SwiftUI

/// A field for a pasted link, with the iOS paste button and the Mac clipboard read on appear.
/// Links are typed as they are, never corrected.
struct LinkField: View {
    let title: LocalizedStringResource
    @Binding var text: String
    let identifier: String
    /// True for the links this field takes, so the clipboard fills in only those.
    let accepts: (String) -> Bool

    var body: some View {
        TextField(String(localized: title), text: $text)
            .autocorrectionDisabled()
            #if os(iOS)
            .textInputAutocapitalization(.never)
            #endif
            .accessibilityIdentifier(identifier)
            .onAppear {
                if text.isEmpty, let copied = Clipboard.copiedText(), accepts(copied) { text = copied }
            }
        #if os(iOS)
        PasteButton(payloadType: String.self) { strings in
            if let pasted = strings.first(where: accepts) { text = pasted }
        }
        #endif
    }
}

/// A link this device hands out: shown whole, copied at once, and shared from the iPhone.
struct LinkCard: View {
    @Environment(\.theme) private var theme
    let link: String
    let identifier: String
    let note: LocalizedStringResource
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            Text(link)
                .font(Theme.mono(.footnote))
                .foregroundStyle(theme.palette.ink)
                .lineLimit(3)
                .textSelection(.enabled)
                .accessibilityIdentifier(identifier)
            if copied {
                SuccessText(String(localized: "Copied. \(String(localized: note))"))
            } else {
                Text(note).font(theme.level(.meta)).foregroundStyle(ControlState.disabled.ink(theme.palette))
            }
            HStack(spacing: Space.xl) {
                Button("Copy", systemImage: "doc.on.doc") {
                    Clipboard.copy(link)
                    copied = true
                }
                .buttonStyle(.borderless)
                #if os(iOS)
                ShareLink(item: link) { Label("Share", systemImage: "square.and.arrow.up") }
                    .buttonStyle(.borderless)
                #endif
            }
            .font(theme.level(.body, .semibold))
        }
        .onAppear {
            Clipboard.copy(link)
            copied = true
        }
    }
}
