import Foundation

/// The waveform of a voice message: loudness levels from 0 to 1 while recording, and the 64
/// points at most the core carries, each from 0 to 255.
enum Waveform {
    static let points = 64
    /// The quietest level that still shows, in decibels; anything below draws as silence.
    static let floor: Float = -50

    /// A level from 0 to 1 for a power the recorder measured in decibels.
    static func level(decibels: Float) -> Float {
        guard decibels.isFinite, decibels > floor else { return 0 }
        return min(1, (decibels - floor) / -floor)
    }

    /// The loudest level of each of up to 64 equal stretches of the recording, as bytes.
    static func sample(_ levels: [Float], count: Int = points) -> Data {
        guard !levels.isEmpty, count > 0 else { return Data() }
        let buckets = min(count, levels.count)
        return Data((0..<buckets).map { bucket in
            let start = bucket * levels.count / buckets
            let end = max(start + 1, (bucket + 1) * levels.count / buckets)
            let loudest = levels[start..<end].max() ?? 0
            return UInt8((max(0, min(1, loudest)) * 255).rounded())
        })
    }

    /// The bars a bubble draws, from the bytes a message carries, each from 0 to 1, spread over
    /// `bars` bars so every voice bubble has the same rhythm.
    static func bars(_ data: Data, count bars: Int) -> [Double] {
        let values = Array(data)
        guard !values.isEmpty, bars > 0 else { return Array(repeating: 0.08, count: max(bars, 0)) }
        return (0..<bars).map { bar in
            let value = values[min(values.count - 1, bar * values.count / bars)]
            return max(0.08, Double(value) / 255)
        }
    }
}
