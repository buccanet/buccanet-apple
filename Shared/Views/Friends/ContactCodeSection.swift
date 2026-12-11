import SwiftUI

/// My code: this person's contact link as a QR code drawn on the device. The link carries the
/// person's card in its fragment, which never reaches the relay.
struct ContactCodeSection: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    @State private var code = CodeState.loading
    @State private var copied = false

    /// The contact link and its QR code once the core made the link, or why it could not.
    private enum CodeState {
        case loading
        case ready(link: String, matrix: QRMatrix)
        case failed(String)
    }

    var body: some View {
        Section {
            CodeTile(state: code).frame(maxWidth: .infinity).padding(.vertical, Space.sm)
            if case let .ready(link, _) = code {
                Button { copy(link) } label: { RowLabel(copied ? "Copied" : "Copy my link", systemImage: "doc.on.doc") }
                    .rowButton()
                    .accessibilityIdentifier("copy-code-link")
            }
        } header: {
            SectionTitle("My code")
        } footer: {
            SectionFooter("""
                A friend scans this code with Scan a code in their Buccanet app. The code and your contact link are \
                the most private way to add you, since the card they carry doesn't pass through the relay.
                """)
        }
        .themedRows()
        .task { await load() }
    }

    private func load() async {
        do {
            let link = try await session.contactLink()
            if let matrix = QRMatrix.encode(link) {
                code = .ready(link: link, matrix: matrix)
            } else {
                code = .failed(ErrorWording.other)
            }
        } catch {
            code = .failed(ErrorWording.message(for: error))
        }
    }

    private func copy(_ link: String) {
        Clipboard.copy(link)
        copied = true
        session.notice = String(localized: "Contact link copied. Whoever opens it can add you and message you.")
    }

    /// The square that holds the code: a spinner while the link is made, the failure, or the code.
    private struct CodeTile: View {
        @Environment(\.theme) private var theme
        let state: CodeState

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: theme.terminal ? 4 : 16, style: .continuous)
            Group {
                switch state {
                case .loading: ProgressView()
                case let .failed(reason): ErrorText(reason).padding(Space.lg)
                case let .ready(_, matrix): QRCodeView(matrix: matrix)
                }
            }
            .frame(maxWidth: 260, maxHeight: 260)
            .aspectRatio(1, contentMode: .fit)
            .background(theme.palette.code.fill, in: shape)
            .clipShape(shape)
            .overlay { if theme.terminal { shape.strokeBorder(theme.palette.action, lineWidth: 1) } }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Your contact code")
            .accessibilityAddTraits(.isImage)
            .accessibilityIdentifier("contact-code")
        }
    }
}
