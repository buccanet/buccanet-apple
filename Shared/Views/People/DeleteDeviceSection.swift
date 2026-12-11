import SwiftUI

/// Delete this device, at the foot of the profile. A system alert says what goes before anything
/// does; once the core deleted the device, the app erases its keys and shows onboarding.
struct DeleteDeviceSection: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    @State private var asking = false
    @State private var busy = false
    @State private var error: String?

    private var otherDevices: Int {
        session.devices.filter { !$0.thisDevice }.count
    }

    var body: some View {
        Section {
            Button(role: .destructive) { asking = true } label: {
                RowLabel("Delete this device…", systemImage: "trash", busy: busy)
            }
                #if os(macOS)
                .rowButton()
                #else
                .font(theme.level(.body))
                .foregroundStyle(theme.palette.error)
                #endif
                .disabled(busy)
                .accessibilityIdentifier("delete-device")
            if let error { ErrorText(error).accessibilityIdentifier("delete-device-error") }
        } footer: {
            SectionFooter("This device leaves your rooms and the relay forgets it. Your other devices keep working.")
        }
        .themedRows()
        .alert("Delete this device?", isPresented: $asking) {
            Button("Delete", role: .destructive, action: delete).accessibilityIdentifier("confirm-delete-device")
            Button("Cancel", role: .cancel) {}.accessibilityIdentifier("cancel-delete-device")
        } message: {
            Text(DeviceDeletion.explanation(otherDevices: otherDevices))
        }
    }

    private func delete() {
        busy = true
        error = nil
        Task {
            do {
                try await session.deleteThisDevice()
            } catch {
                self.error = ErrorWording.message(for: error)
            }
            busy = false
        }
    }
}
