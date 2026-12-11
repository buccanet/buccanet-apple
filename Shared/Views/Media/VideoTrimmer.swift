#if os(iOS)
import SwiftUI
import UIKit

/// The system's video trimmer on the iPhone: a strip of frames with two handles, and a preview at
/// the position chosen. The trimmed copy replaces the item's file; the original stays as it was.
struct VideoTrimmer: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss
    let file: URL
    let trimmed: (URL) -> Void

    static func canTrim(_ file: URL) -> Bool {
        UIVideoEditorController.canEditVideo(atPath: file.path)
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> UIVideoEditorController {
        let editor = UIVideoEditorController()
        editor.videoPath = file.path
        editor.videoQuality = .typeHigh
        editor.delegate = context.coordinator
        return editor
    }

    func updateUIViewController(_ editor: UIVideoEditorController, context: Context) {}

    final class Coordinator: NSObject, UIVideoEditorControllerDelegate, UINavigationControllerDelegate {
        let parent: VideoTrimmer

        init(_ parent: VideoTrimmer) {
            self.parent = parent
        }

        func videoEditorController(_ editor: UIVideoEditorController, didSaveEditedVideoToPath editedVideoPath: String) {
            parent.trimmed(URL(fileURLWithPath: editedVideoPath))
            parent.dismiss()
        }

        func videoEditorControllerDidCancel(_ editor: UIVideoEditorController) {
            parent.dismiss()
        }

        func videoEditorController(_ editor: UIVideoEditorController, didFailWithError error: Error) {
            parent.dismiss()
        }
    }
}

/// Opens the trimmer for a video of the preview, and keeps the trimmed copy in its place.
struct VideoTrimButton: View {
    @Binding var item: MediaItem
    @State private var trimming = false

    var body: some View {
        ViewerButton(symbol: "timeline.selection", label: "Trim") { trimming = true }
            .accessibilityIdentifier("preview-trim")
            .sheet(isPresented: $trimming) {
                VideoTrimmer(file: item.file) { edited in
                    if let copy = try? MediaItem.copying(edited, name: item.name) { item.file = copy.file }
                }
            }
    }
}
#endif
