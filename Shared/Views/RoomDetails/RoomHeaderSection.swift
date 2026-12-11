import PhotosUI
import SwiftUI

/// The top of the room details: the room's photo, title and description. An admin changes the
/// photo, cropped to a square under 64 KB, and edits the title and the description in place.
struct RoomHeaderSection: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let room: RoomInfo
    @State private var photo: CGImage?
    @State private var picked: PhotosPickerItem?
    @State private var title = ""
    @State private var about = ""
    @State private var error: String?

    var body: some View {
        Section {
            VStack(spacing: Space.md) {
                face
                if room.admin && room.peer == nil {
                    PhotosPicker(selection: $picked, matching: .images) { Text("Change photo") }
                        .accessibilityIdentifier("room-photo-change")
                }
            }
            .frame(maxWidth: .infinity)
            .listRowBackground(Color.clear)
            if room.admin && room.peer == nil { editable } else { readOnly }
            if let error { ErrorText(error) }
        }
        .themedRows()
        .task(id: room.photo) { photo = await session.roomPhoto(room.roomId).flatMap(Self.decode) }
        .onAppear { (title, about) = (room.title ?? "", room.description ?? "") }
        .onChange(of: picked) { if let picked { choose(picked) } }
    }

    @ViewBuilder
    private var face: some View {
        if let photo {
            Image(decorative: photo, scale: 1).resizable().scaledToFill().frame(width: 96, height: 96).clipShape(Circle())
                .accessibilityIdentifier("room-photo")
        } else {
            Avatar(face: Face(id: room.roomId, name: session.displayName(room) ?? "", kind: .human), size: 96)
        }
    }

    @ViewBuilder
    private var editable: some View {
        TextField("Room name", text: $title)
            .font(theme.level(.heading))
            .onSubmit { save { try await session.renameRoom(room.roomId, title) } }
            .accessibilityIdentifier("room-title-edit")
        TextField("Add a description", text: $about, axis: .vertical)
            .lineLimit(1...6)
            .accessibilityIdentifier("room-description-edit")
        if about != (room.description ?? "") || title != (room.title ?? "") {
            Button("Save") {
                save {
                    if title != (room.title ?? "") { try await session.renameRoom(room.roomId, title) }
                    if about != (room.description ?? "") { try await session.setRoomDescription(room.roomId, about) }
                }
            }
            .accessibilityIdentifier("room-details-save")
        }
    }

    @ViewBuilder
    private var readOnly: some View {
        Text(verbatim: session.displayName(room) ?? String(localized: "Untitled room"))
            .font(theme.level(.heading))
            .foregroundStyle(theme.palette.ink)
        if let description = room.description, !description.isEmpty {
            Text(verbatim: description).font(theme.level(.body)).foregroundStyle(theme.palette.muted)
                .accessibilityIdentifier("room-description")
        }
    }

    private func choose(_ item: PhotosPickerItem) {
        save {
            guard let data = try await item.loadTransferable(type: Data.self) else { return }
            try await session.setRoomPhoto(room.roomId, from: data)
        }
        picked = nil
    }

    private func save(_ action: @escaping () async throws -> Void) {
        Task {
            do { try await action(); error = nil } catch { self.error = ErrorWording.message(for: error) }
        }
    }

    private static func decode(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}
