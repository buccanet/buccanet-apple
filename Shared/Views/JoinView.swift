import SwiftUI
#if os(macOS)
import AppKit
#endif

struct JoinView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var link = ""
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Invite link", text: $link)
                        .autocorrectionDisabled()
                        .accessibilityIdentifier("invite-link")
                    #if os(iOS)
                    PasteButton(payloadType: String.self) { strings in
                        if let pasted = strings.first(where: Self.isInviteLink) { link = pasted }
                    }
                    #endif
                } footer: {
                    Text("An admin of the room lets you in. The room appears here as soon as they do.")
                }
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle("Join a room")
            .onAppear(perform: takeLinkFromClipboard)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Ask to join") {
                        Task {
                            do { try await session.join(link: link.trimmingCharacters(in: .whitespacesAndNewlines)); dismiss() } catch { self.error = error.localizedDescription }
                        }
                    }
                    .disabled(link.isEmpty)
                }
            }
        }
    }

    /// The whole link goes to the core: its fragment carries the admins' request keys.
    static func isInviteLink(_ text: String) -> Bool {
        text.contains("/join/")
    }

    /// A link copied a moment ago is the one the person wants: macOS reads the clipboard
    /// without asking, iOS offers the paste button instead.
    private func takeLinkFromClipboard() {
        #if os(macOS)
        let copied = NSPasteboard.general.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if link.isEmpty, Self.isInviteLink(copied) { link = copied }
        #endif
    }
}
