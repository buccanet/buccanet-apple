import SwiftUI

/// The person's devices: link a new one by its code, let a waiting one in, unlink one.
struct DevicesView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var link: String?
    @State private var error: String?

    var body: some View {
        NavigationStack {
            List {
                Section("Your devices") {
                    ForEach(session.devices, id: \.deviceId) { device in
                        HStack {
                            Text(device.name)
                            if device.thisDevice { Text("(this device)").foregroundStyle(.secondary) }
                            Spacer()
                            if !device.thisDevice {
                                Button("Unlink", role: .destructive) { unlink(device) }
                                    .buttonStyle(.borderless)
                                    .accessibilityIdentifier("unlink-device")
                            }
                        }
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("device")
                    }
                }
                ForEach(session.waitingDevices, id: \.requestId) { request in
                    WaitingDeviceCard(request: request, letIn: { letIn(request) })
                }
                Section {
                    if let link {
                        LinkCard(link: link, identifier: "device-link", note: "Open it on the new device, then let it in here once both show the same code.")
                    } else {
                        Button("Link a device", action: makeLink).accessibilityIdentifier("link-device")
                    }
                    NavigationLink("Join as a device") { JoinAsDeviceView(close: { dismiss() }) }.accessibilityIdentifier("join-as-device")
                } footer: {
                    Text("Your devices share your contacts and direct chats. A new device joins once you check its code here.")
                }
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle("Devices")
            .toolbar { ToolbarItem { Button("Done") { dismiss() } } }
        }
    }

    private func run(_ action: @escaping () async throws -> Void) {
        Task {
            do { try await action(); error = nil } catch { self.error = error.localizedDescription }
        }
    }

    private func makeLink() {
        run { link = try await session.linkDevice() }
    }

    private func letIn(_ request: PendingJoin) {
        run { try await session.decide(request, approve: true) }
    }

    private func unlink(_ device: DeviceInfo) {
        run { try await session.unlinkDevice(device.deviceId) }
    }
}

private struct WaitingDeviceCard: View {
    let request: PendingJoin
    let letIn: () -> Void

    var body: some View {
        Section("Waiting to join your devices") {
            Text("\(request.name) asks to be one of your devices. Its screen shows this code:")
            Text(request.code ?? "")
                .font(.system(.title, design: .monospaced))
                .accessibilityIdentifier("waiting-code")
            Button("The codes match, let it in", action: letIn)
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("let-in-device")
        }
    }
}
