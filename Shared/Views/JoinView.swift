import SwiftUI

struct JoinView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    @State private var link = ""
    @State private var error: String?
    @State private var busy = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LinkField(title: "Invite link", text: $link, identifier: "invite-link", accepts: Self.isInviteLink)
                } footer: {
                    Text("An admin of the room lets you in. The room appears here as soon as they do.")
                        .font(theme.font(.footnote)).foregroundStyle(theme.palette.muted)
                }
                .themedRows()
                if let error { ErrorText(error).themedRows() }
            }
            .themedList()
            .themedTitle("Join a room")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    if busy {
                        ProgressView().controlSize(.small)
                    } else {
                        Button("Ask to join", action: join).disabled(link.isEmpty)
                    }
                }
            }
        }
        .macSheet(width: 440, height: 320)
    }

    private func join() {
        busy = true
        Task {
            do {
                try await session.join(link: link.trimmingCharacters(in: .whitespacesAndNewlines))
                dismiss()
            } catch {
                self.error = ErrorWording.message(for: error)
                busy = false
            }
        }
    }

    /// The whole link goes to the core: its fragment carries the admins' request keys.
    static func isInviteLink(_ text: String) -> Bool {
        text.contains("/join/")
    }
}
