import SwiftUI
#if os(iOS)
import Photos
#else
import AppKit
#endif

/// Saves the photo or video shown: into the Photos library on the iPhone, where the system asks
/// once to add to it, and through a save panel on the Mac.
struct MediaSaveButton: View {
    @Environment(Session.self) private var session
    let file: URL
    let video: Bool

    var body: some View {
        ViewerButton(symbol: "square.and.arrow.down", label: "Save", action: save)
            .accessibilityIdentifier("viewer-save")
    }

    private func save() {
        #if os(iOS)
        Task {
            let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
            guard status == .authorized || status == .limited else {
                session.notice = String(localized: "Buccanet can't add to your photos. Allow it in Settings, under Privacy, Photos.")
                return
            }
            do {
                try await PHPhotoLibrary.shared().performChanges { [file, video] in
                    if video {
                        PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: file)
                    } else {
                        PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: file)
                    }
                }
                session.notice = video ? String(localized: "Video saved to Photos.") : String(localized: "Photo saved to Photos.")
            } catch {
                session.notice = String(localized: "This could not be saved to Photos.")
            }
        }
        #else
        let panel = NSSavePanel()
        panel.nameFieldStringValue = file.lastPathComponent
        guard panel.runModal() == .OK, let target = panel.url else { return }
        do {
            if FileManager.default.fileExists(atPath: target.path) { try FileManager.default.removeItem(at: target) }
            try FileManager.default.copyItem(at: file, to: target)
        } catch {
            session.notice = String(localized: "This could not be saved there.")
        }
        #endif
    }
}
