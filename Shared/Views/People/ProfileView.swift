import PhotosUI
import SwiftUI

/// The person's own face, the photo every room and contact sees, on the iPhone the look of the
/// app (the Mac keeps it in its Settings window), how notifications arrive, what the device shares with the rooms, the Terms
/// of Use and the Privacy Policy, and Delete this device.
struct ProfileView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    /// True in a sheet; as a tab of the iPhone the view has no Done.
    @Environment(\.isPresented) private var presented
    @Environment(\.theme) private var theme
    @State private var picked: PhotosPickerItem?
    @State private var busy = false
    @State private var error: String?
    @State private var starred = false

    var body: some View {
        NavigationStack {
            GroupedList {
                Section {
                    header.frame(maxWidth: .infinity).listRowBackground(Color.clear)
                }
                photoSection
                if let error { ErrorText(error).accessibilityIdentifier("profile-error").themedRows() }
                places
                #if os(iOS)
                PresetSection(title: "Appearance")
                #endif
                PrivacySection()
                legal
                DeleteDeviceSection()
            }
            .themedList()
            .themedTitle("Profile")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    if presented { Button("Done") { dismiss() }.accessibilityIdentifier("profile-done") }
                }
            }
            .onChange(of: picked) { if let picked { choose(picked) } }
            .sheet(isPresented: $starred) { StarredView { dismiss() }.themed() }
        }
        .macSheet(width: 420, height: 560)
    }

    private var photoSection: some View {
        Section {
            PhotosPicker(selection: $picked, matching: .images) { RowLabel("Choose photo", systemImage: "photo") }
                .rowButton()
                .disabled(busy)
                .accessibilityIdentifier("choose-photo")
            if session.myPhoto != nil { removePhoto }
        } footer: {
            SectionFooter("Everyone in your rooms and your contacts sees this photo. Your other devices use it too.")
        }
        .themedRows()
    }

    /// The starred messages, and how notifications arrive.
    private var places: some View {
        Section {
            Button { starred = true } label: { RowLabel("Starred messages", systemImage: "star") }
                .rowButton()
                .accessibilityIdentifier("starred-messages")
            NavigationLink { NotificationSettingsView() } label: { RowLabel("Notifications", systemImage: "bell") }
                .accessibilityIdentifier("notification-settings")
        }
        .themedRows()
    }

    private var legal: some View {
        Section {
            Link(destination: LegalLinks.terms) { RowLabel("Terms of Use", systemImage: "doc.text") }
                .rowButton()
                .accessibilityIdentifier("terms-link")
            Link(destination: LegalLinks.privacy) { RowLabel("Privacy Policy", systemImage: "hand.raised") }
                .rowButton()
                .accessibilityIdentifier("privacy-link")
        } header: {
            SectionTitle("Terms and privacy")
        }
        .themedRows()
    }

    /// The Mac draws it as a push button in the error colour; the iPhone as red text in the list.
    private var removePhoto: some View {
        Button(role: .destructive) { run { try await session.removePhoto() } } label: {
            RowLabel("Remove photo", systemImage: "trash")
        }
            #if os(macOS)
            .rowButton()
            #else
            .font(theme.level(.body))
            .foregroundStyle(theme.palette.error)
            #endif
            .disabled(busy)
            .accessibilityIdentifier("remove-photo")
    }

    private var header: some View {
        VStack(spacing: Space.sm) {
            ZStack {
                if let face = session.myFace { Avatar(face: face, size: 112) }
                if busy { ProgressView().controlSize(.large) }
            }
            Text(verbatim: session.me?.name ?? "")
                .font(theme.level(.title, .bold))
                .foregroundStyle(theme.palette.ink)
                .accessibilityAddTraits(.isHeader)
        }
        .padding(.vertical, Space.sm)
        .accessibilityIdentifier("profile-face")
    }

    /// Reads the picked image, sizes it on a background thread, and sets it.
    private func choose(_ item: PhotosPickerItem) {
        run {
            guard let data = try await item.loadTransferable(type: Data.self) else { throw ProfilePhoto.Failure.unreadable }
            let jpeg = try await Task.detached(priority: .userInitiated) { try ProfilePhoto.jpeg(from: data) }.value
            try await session.setPhoto(jpeg)
        }
    }

    private func run(_ action: @escaping () async throws -> Void) {
        busy = true
        error = nil
        Task {
            do { try await action() } catch { self.error = Self.wording(error) }
            busy = false
            picked = nil
        }
    }

    private static func wording(_ error: Error) -> String {
        if error is ProfilePhoto.Failure { return String(localized: "This image could not be used as a photo. Pick another one.") }
        return ErrorWording.message(for: error)
    }
}
