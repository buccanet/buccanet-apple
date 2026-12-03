import SwiftUI

/// This app joins a person's devices from a device link and shows the code to check there.
struct JoinAsDeviceView: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    /// Closes the Devices sheet this page sits in.
    let close: () -> Void
    @State private var link = ""
    @State private var code: String?
    @State private var error: String?

    var body: some View {
        Form {
            if let code {
                Section {
                    Text(code)
                        .font(Theme.mono(.largeTitle, .bold))
                        .foregroundStyle(theme.palette.ink)
                        .accessibilityIdentifier("device-code")
                    if session.devices.count > 1 {
                        Text("This device is now one of your devices, with your contacts and direct chats.")
                            .font(theme.font(.body))
                            .accessibilityIdentifier("device-joined")
                        ActionButton(title: "Open your chats", wide: true, action: close)
                            .accessibilityIdentifier("device-done")
                    } else {
                        Text("Your other device shows the same code. Let this one in there, and keep this app open.")
                            .font(theme.font(.body))
                            .foregroundStyle(theme.palette.muted)
                    }
                }
                .themedRows()
            } else {
                Section {
                    LinkField(title: "Device link", text: $link, identifier: "device-link-field", accepts: Self.isDeviceLink)
                    Button("Ask to join", action: ask)
                        .font(theme.font(.body, .semibold))
                        .disabled(!Self.isDeviceLink(link))
                        .accessibilityIdentifier("ask-join-device")
                } footer: {
                    Text("Open Link a device on your other device and paste its link here.")
                        .font(theme.font(.footnote)).foregroundStyle(theme.palette.muted)
                }
                .themedRows()
            }
            if let error { ErrorText(error).themedRows() }
        }
        .themedList()
        .themedTitle("Join as a device")
    }

    static func isDeviceLink(_ text: String) -> Bool {
        text.contains("/link/")
    }

    private func ask() {
        Task {
            do { code = try await session.joinAsDevice(link: link.trimmingCharacters(in: .whitespacesAndNewlines)) } catch { self.error = ErrorWording.message(for: error) }
        }
    }
}
