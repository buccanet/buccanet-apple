@preconcurrency import AVFoundation
import CoreGraphics
import Foundation

/// Turns a picked video into what the core sends: H.264 in an MP4 within the attachment limit, with its
/// size, its length and a thumbnail of 8 KB at most. The platform's encoder does the work, off the
/// main actor; a long video drops to a smaller preset until it fits.
enum VideoPreparation {
    /// The most an attachment holds, as the core counts it; it refuses more.
    static let limit = Int(attachmentMaxBytes())

    struct Prepared {
        let file: URL
        let width: Int
        let height: Int
        let durationMs: UInt64
        let thumbnail: Data
    }

    enum Failure: Error {
        case unreadable
        case tooLong
    }

    /// The presets tried in turn, largest first; HD starts at 1080p.
    static func presets(hd: Bool) -> [String] {
        let all = [AVAssetExportPreset1920x1080, AVAssetExportPreset1280x720, AVAssetExportPreset960x540, AVAssetExportPreset640x480]
        return hd ? all : Array(all.dropFirst())
    }

    static func prepare(_ source: URL, hd: Bool) async throws -> Prepared {
        let asset = AVURLAsset(url: source)
        let duration = try await asset.load(.duration)
        guard let track = try await asset.loadTracks(withMediaType: .video).first else { throw Failure.unreadable }
        let (natural, transform) = try await track.load(.naturalSize, .preferredTransform)
        let upright = natural.applying(transform)
        for preset in presets(hd: hd) {
            let output = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".mp4")
            guard let session = AVAssetExportSession(asset: asset, presetName: preset) else { continue }
            session.outputFileType = .mp4
            session.shouldOptimizeForNetworkUse = true
            session.fileLengthLimit = Int64(limit)
            try await export(session, to: output)
            let size = (try? output.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            // An export cut at the length limit ends early; a smaller preset keeps the whole video.
            let kept = try await AVURLAsset(url: output).load(.duration)
            if size > 0, size <= limit, kept.seconds >= duration.seconds - 0.5 {
                let thumbnail = try await thumbnail(asset) ?? Data()
                return Prepared(
                    file: output, width: Int(abs(upright.width)), height: Int(abs(upright.height)),
                    durationMs: UInt64(max(duration.seconds, 0) * 1000), thumbnail: thumbnail
                )
            }
            try? FileManager.default.removeItem(at: output)
        }
        throw Failure.tooLong
    }

    private static func export(_ session: AVAssetExportSession, to output: URL) async throws {
        if #available(iOS 18, macOS 15, *) {
            try await session.export(to: output, as: .mp4)
        } else {
            session.outputURL = output
            await session.export()
            if let error = session.error { throw error }
        }
    }

    /// A frame of a received or sent video at a size for its bubble, read from its bytes.
    static func frame(of attachment: AttachmentView, bytes: Data, longestSide: Int) async -> CGImage? {
        guard let file = try? MediaCache.file(for: attachment, bytes: bytes) else { return nil }
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: file))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: longestSide, height: longestSide)
        return try? await generator.image(at: CMTime(seconds: 1, preferredTimescale: 600)).image
    }

    /// The frame a second in, or the first, as a small JPEG.
    static func thumbnail(_ asset: AVAsset) async throws -> Data? {
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 320, height: 320)
        let image = try await generator.image(at: CMTime(seconds: 1, preferredTimescale: 600)).image
        return ImagePreparation.thumbnail(of: image)
    }
}
