import SwiftUI

/// This app joins a person's devices from a device link and shows the code to check there.
struct JoinAsDeviceView: View {
    @Environment(Session.self) private var session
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
                        .font(.system(size: 44, weight: .semibold, design: .monospaced))
                        .accessibilityIdentifier("device-code")
                    if session.devices.count > 1 {
                        Text("This device is now one of your devices, with your contacts and direct chats.")
                            .accessibilityIdentifier("device-joined")
                        Button("Open your chats", action: close)
                            .buttonStyle(.borderedProminent)
                            .accessibilityIdentifier("device-done")
                    } else {
                        Text("Your other device shows the same code: let this one in there. Keep this app open.")
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                Section {
                    LinkField(title: "Device link", text: $link, identifier: "device-link-field", accepts: Self.isDeviceLink)
                    Button("Ask to join", action: ask)
                        .disabled(!Self.isDeviceLink(link))
                        .accessibilityIdentifier("ask-join-device")
                } footer: {
                    Text("Open Link a device on your other device and paste its link here.")
                }
            }
            if let error { Text(error).foregroundStyle(.red) }
        }
        .navigationTitle("Join as a device")
    }

    static func isDeviceLink(_ text: String) -> Bool {
        text.contains("/link/")
    }

    private func ask() {
        Task {
            do { code = try await session.joinAsDevice(link: link.trimmingCharacters(in: .whitespacesAndNewlines)) } catch { self.error = error.localizedDescription }
        }
    }
}
