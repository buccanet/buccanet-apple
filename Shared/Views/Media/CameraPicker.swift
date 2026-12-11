#if os(iOS)
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// The system camera, for a photo or a video taken now. What it shoots goes to the preview like a
/// picked photo; nothing is kept in the person's library.
struct CameraPicker: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss
    let picked: (MediaItem) -> Void

    static var available: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let controller = UIImagePickerController()
        controller.sourceType = .camera
        controller.mediaTypes = [UTType.image.identifier, UTType.movie.identifier]
        controller.videoQuality = .typeHigh
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker

        init(_ parent: CameraPicker) {
            self.parent = parent
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let movie = info[.mediaURL] as? URL, let item = try? MediaItem.copying(movie) {
                parent.picked(item)
            } else if let photo = info[.originalImage] as? UIImage, let data = photo.jpegData(compressionQuality: 0.95),
                      let item = try? MediaItem.keeping(data, type: .jpeg, name: String(localized: "Photo") + ".jpg") {
                parent.picked(item)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
#endif
