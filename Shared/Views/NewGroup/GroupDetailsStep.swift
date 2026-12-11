import PhotosUI
import SwiftUI

/// The second step of a new group: its name, its photo cut to a square under 64 KB, and what it is about.
struct GroupDetailsStep: View {
    @Environment(\.theme) private var theme
    @Bindable var form: GroupForm
    let next: () -> Void
    @State private var picked: PhotosPickerItem?
    @State private var error: String?

    var body: some View {
        GroupedList {
            Section {
                VStack(spacing: Space.sm) {
                    face
                    PhotosPicker(selection: $picked, matching: .images) { Text(form.photo.isEmpty ? "Add photo" : "Change photo") }
                        .accessibilityIdentifier("group-photo")
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }
            Section {
                TextField("Name", text: $form.title).accessibilityIdentifier("room-title")
                TextField("Description", text: $form.about, axis: .vertical)
                    .lineLimit(1...6)
                    .accessibilityIdentifier("group-description")
            } footer: {
                SectionFooter("Everyone in the room sees its name, photo and description, people and agents alike.")
            }
            .themedRows()
            if let error { ErrorText(error).themedRows() }
        }
        .themedList()
        .themedTitle("Name and photo")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Next", action: next)
                    .disabled(form.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("group-next")
            }
        }
        .onChange(of: picked) { if let picked { choose(picked) } }
    }

    @ViewBuilder
    private var face: some View {
        if let image = Self.decode(form.photo) {
            Image(decorative: image, scale: 1).resizable().scaledToFill().frame(width: 96, height: 96).clipShape(Circle())
        } else {
            Avatar(face: Face(id: "new-group", name: form.title.isEmpty ? "?" : form.title, kind: .human), size: 96)
        }
    }

    private func choose(_ item: PhotosPickerItem) {
        Task {
            do {
                guard let data = try await item.loadTransferable(type: Data.self) else { return }
                form.photo = try ProfilePhoto.jpeg(from: data)
                error = nil
            } catch {
                self.error = String(localized: "This photo could not be used. Pick another one.")
            }
            picked = nil
        }
    }

    private static func decode(_ data: Data) -> CGImage? {
        guard !data.isEmpty, let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}
