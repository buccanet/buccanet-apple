import PhotosUI
import SwiftUI

/// The person's own face, the photo every room and contact sees, and on the iPhone the look of the
/// app; the Mac keeps the look in its Settings window.
struct ProfileView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    @State private var picked: PhotosPickerItem?
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    header.frame(maxWidth: .infinity).listRowBackground(Color.clear)
                }
                Section {
                    PhotosPicker(selection: $picked, matching: .images) {
                        Label("Choose photo", systemImage: "photo")
                    }
                    .font(theme.font(.body, .semibold))
                    .disabled(busy)
                    .accessibilityIdentifier("choose-photo")
                    if session.myPhoto != nil {
                        Button("Remove photo", systemImage: "trash", role: .destructive) { run { try await session.removePhoto() } }
                            .font(theme.font(.body))
                            .foregroundStyle(theme.palette.error)
                            .disabled(busy)
                            .accessibilityIdentifier("remove-photo")
                    }
                } footer: {
                    Text("Everyone in your rooms and your contacts sees this photo. Your other devices use it too.")
                        .font(theme.font(.footnote)).foregroundStyle(theme.palette.muted)
                }
                .themedRows()
                if let error { ErrorText(error).accessibilityIdentifier("profile-error").themedRows() }
                #if os(iOS)
                PresetSection(title: "Appearance")
                #endif
            }
            .themedList()
            .themedTitle("Profile")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.accessibilityIdentifier("profile-done") }
            }
            .onChange(of: picked) { if let picked { choose(picked) } }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 420)
        #endif
    }

    private var header: some View {
        VStack(spacing: 10) {
            ZStack {
                if let face = session.myFace { Avatar(face: face, size: 112) }
                if busy { ProgressView().controlSize(.large) }
            }
            Text(session.me?.name ?? "")
                .font(theme.font(.title2, .bold))
                .foregroundStyle(theme.palette.ink)
                .accessibilityAddTraits(.isHeader)
        }
        .padding(.vertical, 8)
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
        if error is ProfilePhoto.Failure { return "This image could not be used as a photo. Pick another one." }
        return ErrorWording.message(for: error)
    }
}
