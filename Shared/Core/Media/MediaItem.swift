import CoreGraphics
import Foundation
import UniformTypeIdentifiers

/// Something the person picked to send, before it leaves: where its bytes are, the caption the
/// person wrote for it, and the edits made in the preview. The original stays untouched; edits
/// apply when the attachment is prepared.
struct MediaItem: Identifiable, Equatable, Sendable {
    enum Kind: Sendable {
        case image
        case video
        case file
    }

    let id: UUID
    let kind: Kind
    /// A file the app may read: a copy in the app's temporary folder. Trimming a video replaces it.
    var file: URL
    let name: String
    let type: UTType
    var caption = ""
    var edits = ImageEdits()

    init(kind: Kind, file: URL, name: String, type: UTType) {
        id = UUID()
        self.kind = kind
        self.file = file
        self.name = name
        self.type = type
    }

    /// The kind a picked file sends as, from its type.
    static func kind(of type: UTType) -> Kind {
        if type.conforms(to: .image) && !type.conforms(to: .svg) { return .image }
        if type.conforms(to: .movie) || type.conforms(to: .video) { return .video }
        return .file
    }

    /// Copies a picked file into the temporary folder, so it stays readable once the picker's
    /// access ends. Reading a file outside the sandbox needs its security scope.
    static func copying(_ source: URL, name: String? = nil) throws -> MediaItem {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        let type = UTType(filenameExtension: source.pathExtension) ?? .data
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let copy = folder.appendingPathComponent(name ?? source.lastPathComponent)
        try FileManager.default.copyItem(at: source, to: copy)
        return MediaItem(kind: kind(of: type), file: copy, name: copy.lastPathComponent, type: type)
    }

    /// Keeps picked bytes, such as a pasted image or a camera shot, in a temporary file.
    static func keeping(_ data: Data, type: UTType, name: String) throws -> MediaItem {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).\(type.preferredFilenameExtension ?? "bin")")
        try data.write(to: file)
        return MediaItem(kind: kind(of: type), file: file, name: name, type: type)
    }
}

/// The edits of an image in the preview: a crop in unit coordinates of the upright image, quarter
/// turns clockwise, and the strokes drawn over it in unit coordinates of the cropped result.
struct ImageEdits: Equatable, Sendable {
    var crop = CGRect(x: 0, y: 0, width: 1, height: 1)
    var quarterTurns = 0
    var strokes: [Stroke] = []

    var isEmpty: Bool { crop == CGRect(x: 0, y: 0, width: 1, height: 1) && quarterTurns % 4 == 0 && strokes.isEmpty }

    struct Stroke: Equatable, Sendable {
        var points: [CGPoint]
        /// The pen's place in `Swatches.pens`.
        var pen: Int
        /// The line width as a share of the image's shorter side.
        var width: CGFloat = 0.012
    }
}
