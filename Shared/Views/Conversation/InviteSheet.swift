import SwiftUI

/// A room's invite link, made by + in the composer or Invite with a link in the menu. Copy invite also
/// copies the command an AI agent runs to join, as the Android app does.
struct InviteSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    let link: String
    @State private var copied = false

    var body: some View {
        NavigationStack {
            GroupedList {
                Section {
                    Text("Send this link to a person or an AI agent. You let each of them in once they ask.")
                        .font(theme.level(.body))
                        .foregroundStyle(theme.palette.ink)
                    Text(link)
                        .font(Theme.mono(.footnote))
                        .foregroundStyle(theme.palette.muted)
                        .lineLimit(4)
                        .textSelection(.enabled)
                        .accessibilityIdentifier("invite-link-text")
                } footer: {
                    SectionFooter(copied ? "Copied, with the command an agent runs to join." : "Copy invite also copies the command an AI agent runs to join.")
                }
                .themedRows()
                Section {
                    ActionButton(title: copied ? "Copied" : "Copy invite", systemImage: "doc.on.doc", wide: true) {
                        Clipboard.copy(inviteMessage(link: link))
                        copied = true
                    }
                    .accessibilityIdentifier("copy-invite")
                    #if os(iOS)
                    ShareLink(item: inviteMessage(link: link)) {
                        Label("Share", systemImage: "square.and.arrow.up").font(theme.level(.body))
                    }
                    #endif
                }
                .themedRows()
            }
            .themedList()
            .themedTitle("Invite to this room")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        #if os(iOS)
        .presentationDetents([.medium, .large])
        #endif
        .macSheet(width: 420, height: 320)
    }
}
