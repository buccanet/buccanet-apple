import SwiftUI

/// A field for a pasted link, with the iOS paste button and the Mac clipboard read on appear.
/// Links are typed as they are, never corrected.
struct LinkField: View {
    let title: String
    @Binding var text: String
    let identifier: String
    /// True for the links this field takes, so the clipboard fills in only those.
    let accepts: (String) -> Bool

    var body: some View {
        TextField(title, text: $text)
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
    let link: String
    let identifier: String
    let note: String
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(link)
                .font(.caption.monospaced())
                .lineLimit(3)
                .textSelection(.enabled)
                .accessibilityIdentifier(identifier)
            Text(copied ? "Copied. \(note)" : note).font(.footnote).foregroundStyle(.secondary)
            HStack {
                Button("Copy") {
                    Clipboard.copy(link)
                    copied = true
                }
                #if os(iOS)
                ShareLink(item: link) { Label("Share", systemImage: "square.and.arrow.up") }
                #endif
            }
        }
        .onAppear {
            Clipboard.copy(link)
            copied = true
        }
    }
}
