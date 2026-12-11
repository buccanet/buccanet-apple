@preconcurrency import AVFoundation
import Foundation
import Observation
#if os(iOS)
import UIKit
#endif

/// The one player of voice messages in the app: bubbles and the mini player all read it, so a
/// message keeps playing after its room closes. It plays the next voice message of the room once
/// one ends, keeps the speed chosen, and on the iPhone moves the sound to the earpiece while the
/// phone is held to the ear.
@MainActor
@Observable
final class VoicePlayer {
    static let shared = VoicePlayer()

    /// What plays now, or played last and stands paused.
    private(set) var current: ViewerItem?
    private(set) var playing = false
    /// Where playback stands, in seconds, and the length of what plays.
    private(set) var position: TimeInterval = 0
    private(set) var duration: TimeInterval = 0
    /// The speed, kept for the next message too.
    private(set) var rate: Float = 1
    /// The voice messages that play after the current one, in order.
    @ObservationIgnored private var queue: [ViewerItem] = []
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var ticker: Timer?
    @ObservationIgnored private var finish: Finish?
    @ObservationIgnored private var load: (@MainActor (String) async -> Data?)?
    @ObservationIgnored var observers: [NSObjectProtocol] = []

    static let rates: [Float] = [1, 1.5, 2]

    private init() {}

    var progress: Double { duration > 0 ? min(1, position / duration) : 0 }

    func isCurrent(_ attachmentId: String) -> Bool { current?.attachment.id == attachmentId }

    /// Plays a voice message from its start, or from where it paused, then those that follow it.
    func play(_ item: ViewerItem, next: [ViewerItem], load: @escaping @MainActor (String) async -> Data?) async {
        self.load = load
        queue = next
        if isCurrent(item.attachment.id), let player {
            resume(player)
            return
        }
        await start(item, at: 0)
    }

    func pause() {
        player?.pause()
        playing = false
        stopTicking()
        setProximity(false)
    }

    func toggle() {
        if playing { pause() } else if let player { resume(player) }
    }

    /// Moves to a share of the length; the bar shows it at once and the player follows.
    func seek(to fraction: Double, of item: ViewerItem, load: @escaping @MainActor (String) async -> Data?) async {
        if !isCurrent(item.attachment.id) {
            self.load = load
            queue = []
            await start(item, at: 0, paused: true)
        }
        guard let player else { return }
        player.currentTime = max(0, min(1, fraction)) * player.duration
        position = player.currentTime
    }

    func cycleRate() {
        let index = Self.rates.firstIndex(of: rate) ?? 0
        rate = Self.rates[(index + 1) % Self.rates.count]
        player?.rate = rate
    }

    /// Ends playback and closes the mini player.
    func close() {
        pause()
        player = nil
        current = nil
        queue = []
        position = 0
    }

    private func start(_ item: ViewerItem, at time: TimeInterval, paused: Bool = false) async {
        pause()
        guard let load, let bytes = await load(item.attachment.id),
              let file = try? MediaCache.file(for: item.attachment, bytes: bytes),
              let player = try? AVAudioPlayer(contentsOf: file) else { return }
        try? Self.playbackSession(earpiece: false)
        let finish = Finish { [weak self] in Task { @MainActor in await self?.next() } }
        player.delegate = finish
        player.enableRate = true
        player.rate = rate
        player.currentTime = time
        player.prepareToPlay()
        self.finish = finish
        self.player = player
        current = item
        duration = player.duration
        position = time
        watch()
        if !paused { resume(player) }
    }

    private func resume(_ player: AVAudioPlayer) {
        player.rate = rate
        playing = player.play()
        startTicking()
        setProximity(playing)
    }

    /// One message ended: the next of the room plays, else the player stops at the end.
    private func next() async {
        guard !queue.isEmpty else {
            pause()
            position = 0
            player?.currentTime = 0
            return
        }
        let item = queue.removeFirst()
        await start(item, at: 0)
    }

    private func startTicking() {
        stopTicking()
        ticker = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.position = self?.player?.currentTime ?? 0 }
        }
    }

    private func stopTicking() {
        ticker?.invalidate()
        ticker = nil
    }

    /// Delivers the end of a message from the player's delegate.
    private final class Finish: NSObject, AVAudioPlayerDelegate, @unchecked Sendable {
        let done: @Sendable () -> Void
        init(_ done: @escaping @Sendable () -> Void) { self.done = done }
        func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) { done() }
    }
}
