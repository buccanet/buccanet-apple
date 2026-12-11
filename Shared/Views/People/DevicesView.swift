import SwiftUI

/// The person's devices: link a new one by its code, let a waiting one in, unlink one.
struct DevicesView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    @State private var link: String?
    @State private var error: String?
    @State private var joining = false

    var body: some View {
        NavigationStack {
            GroupedList {
                Section {
                    ForEach(session.devices, id: \.deviceId) { device in
                        DeviceRow(device: device) { unlink(device) }
                    }
                } header: {
                    SectionTitle("Your devices")
                }
                .themedRows()
                ForEach(session.waitingDevices, id: \.requestId) { request in
                    WaitingDeviceCard(request: request, letIn: { letIn(request) })
                }
                Section {
                    if let link {
                        LinkCard(link: link, identifier: "device-link", note: "Open it on the new device, then let it in here once both show the same code.")
                    } else {
                        Button(action: makeLink) { RowLabel("Link a device") }
                            .rowButton()
                            .accessibilityIdentifier("link-device")
                    }
                    joinAsDevice
                } footer: {
                    SectionFooter("Your devices share your contacts and direct chats. A new device joins once you check its code here.")
                }
                .themedRows()
                if let error { ErrorText(error).themedRows() }
            }
            .themedList()
            .themedTitle("Devices")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .macSheet(width: 480, height: 560)
    }

    /// The page that makes this app one of the person's devices. The iPhone opens it from a row with
    /// a chevron, the Mac from a push button.
    @ViewBuilder
    private var joinAsDevice: some View {
        #if os(macOS)
        Button { joining = true } label: { RowLabel("Join as a device") }
            .rowButton()
            .accessibilityIdentifier("join-as-device")
            .navigationDestination(isPresented: $joining) { JoinAsDeviceView(close: { dismiss() }) }
        #else
        NavigationLink { JoinAsDeviceView(close: { dismiss() }) } label: {
            Text("Join as a device").font(theme.level(.body)).foregroundStyle(theme.palette.ink)
        }
        .accessibilityIdentifier("join-as-device")
        #endif
    }

    private func run(_ action: @escaping () async throws -> Void) {
        Task {
            do { try await action(); error = nil } catch { self.error = ErrorWording.message(for: error) }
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

private struct DeviceRow: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let device: DeviceInfo
    let unlink: () -> Void

    var body: some View {
        HStack(spacing: Space.md) {
            face
            VStack(alignment: .leading, spacing: Space.xs / 2) {
                Text(device.name).font(theme.level(.body, .semibold)).foregroundStyle(theme.palette.ink)
                if device.thisDevice { Text("This device").font(theme.level(.secondary)).foregroundStyle(theme.palette.muted) }
            }
            Spacer(minLength: Space.sm)
            if !device.thisDevice {
                Button("Unlink", role: .destructive, action: unlink)
                    .buttonStyle(.borderless)
                    .font(theme.level(.body))
                    .accessibilityIdentifier("unlink-device")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("device")
    }

    /// Every device of the person shares the person's photo; without one the row shows a device.
    @ViewBuilder
    private var face: some View {
        if let photo = session.myPhoto {
            Avatar(face: Face(id: device.deviceId, name: device.name, kind: .human, photo: photo), size: 40)
        } else {
            Image(systemName: "laptopcomputer.and.iphone")
                .symbolRenderingMode(.monochrome)
                .font(theme.level(.body))
                .foregroundStyle(theme.palette.tint)
                .frame(width: 40, height: 40)
                .background(theme.palette.quietFill, in: RoundedRectangle(cornerRadius: theme.terminal ? 4 : 12, style: .continuous))
        }
    }
}

private struct WaitingDeviceCard: View {
    @Environment(\.theme) private var theme
    let request: PendingJoin
    let letIn: () -> Void

    var body: some View {
        Section {
            Text("\(request.name) asks to be one of your devices. Its screen shows this code:")
                .font(theme.level(.body)).foregroundStyle(theme.palette.ink)
            Text(verbatim: request.code ?? "")
                .font(Theme.mono(.largeTitle, .bold))
                .foregroundStyle(theme.palette.ink)
                .accessibilityIdentifier("waiting-code")
            ActionButton(title: "The codes match, let it in", command: "let it in", wide: true, action: letIn)
                .accessibilityIdentifier("let-in-device")
        } header: {
            SectionTitle("Waiting to join your devices")
        }
        .themedRows()
    }
}
