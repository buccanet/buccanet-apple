@preconcurrency import AVFoundation
import SwiftUI

/// The composer while a voice message is recorded or waits to be sent. Held: the timer, the live
/// waveform and the hint to slide left. Locked: Delete, the timer and waveform, Pause or Resume,
/// Stop to listen first, and Send. Stopped: a small player of the recording with Delete and Send;
/// listening creates no message.
struct VoiceRecordingRow: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let recorder: VoiceRecorder
    let roomId: String
    let replyTo: String?
    @State private var listener = PreviewListener()

    var body: some View {
        HStack(spacing: Space.sm) {
            if case let .preview(file, duration) = recorder.phase {
                previewControls(file: file, duration: duration)
            } else if recorder.locked {
                lockedControls
            } else {
                holdingLine
            }
        }
        .frame(minHeight: Size.touch)
        .onDisappear { listener.stop() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("voice-recording")
    }

    private var timer: some View {
        HStack(spacing: Space.xs) {
            Circle().fill(theme.palette.error).frame(width: Space.sm, height: Space.sm)
                .opacity(recorder.phase == .recording ? 1 : 0.3)
            Text(verbatim: MediaFormat.duration(recorder.elapsed.timeInterval))
                .font(theme.level(.body).monospacedDigit())
                .foregroundStyle(theme.palette.ink)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("voice-timer")
    }

    private var liveWave: some View {
        WaveformBars(levels: recorder.levels.suffix(40).map { max(0.08, Double($0)) }, progress: 1, ink: theme.palette.ink)
            .frame(height: 24)
            .frame(maxWidth: .infinity)
    }

    private var holdingLine: some View {
        Group {
            timer
            liveWave
            Label("Slide to cancel", systemImage: "chevron.left")
                .font(theme.level(.meta))
                .foregroundStyle(theme.palette.muted)
                .lineLimit(1)
        }
    }

    private var lockedControls: some View {
        Group {
            iconButton("trash", label: "Delete recording", id: "voice-delete") { delete() }
            timer
            liveWave
            if recorder.phase == .paused {
                iconButton("mic.fill", label: "Resume", id: "voice-resume") { recorder.resume() }
            } else {
                iconButton("pause.fill", label: "Pause", id: "voice-pause") { recorder.pause() }
            }
            iconButton("stop.fill", label: "Stop and listen", id: "voice-stop") { recorder.stopForPreview() }
            sendButton
        }
    }

    private func previewControls(file: URL, duration: Duration) -> some View {
        Group {
            iconButton("trash", label: "Delete recording", id: "voice-delete") { delete() }
            iconButton(listener.playing ? "pause.fill" : "play.fill", label: "Listen", id: "voice-listen") { listener.toggle(file) }
            WaveformBars(levels: Waveform.bars(Waveform.sample(recorder.levels), count: 36), progress: listener.progress, ink: theme.palette.ink)
                .frame(height: 24)
                .frame(maxWidth: .infinity)
            Text(verbatim: MediaFormat.duration(duration.timeInterval))
                .font(theme.level(.meta).monospacedDigit())
                .foregroundStyle(theme.palette.muted)
            sendButton
        }
    }

    /// Deletes the recording, and the room's voice draft with it.
    private func delete() {
        listener.stop()
        recorder.cancel()
        VoiceDrafts.shared.remove(roomId)
    }

    private var sendButton: some View {
        Button {
            listener.stop()
            VoiceSending.send(recorder, roomId: roomId, replyTo: replyTo, session: session)
        } label: {
            Image(systemName: "paperplane.fill")
                .font(theme.level(.body, .semibold))
                .foregroundStyle(theme.palette.onAction)
                .frame(width: Size.touch, height: Size.touch)
                .background(theme.palette.action, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Send voice message")
        .accessibilityIdentifier("voice-send")
    }

    private func iconButton(_ symbol: String, label: LocalizedStringKey, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(theme.level(.body, .semibold))
                .foregroundStyle(symbol == "trash" ? theme.palette.error : theme.palette.ink)
                .frame(width: Size.touch, height: Size.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }
}

/// Plays the recording before it is sent, apart from the app's voice player.
@MainActor
@Observable
final class PreviewListener {
    private(set) var playing = false
    private(set) var progress: Double = 0
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var ticker: Timer?

    func toggle(_ file: URL) {
        if playing {
            player?.pause()
            playing = false
            return
        }
        if player == nil {
            try? VoicePlayer.playbackSession(earpiece: false)
            player = try? AVAudioPlayer(contentsOf: file)
        }
        playing = player?.play() ?? false
        ticker?.invalidate()
        ticker = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
    }

    func stop() {
        player?.stop()
        ticker?.invalidate()
        playing = false
    }

    private func tick() {
        guard let player else { return }
        progress = player.duration > 0 ? player.currentTime / player.duration : 0
        if !player.isPlaying && playing {
            playing = false
            progress = 0
            ticker?.invalidate()
        }
    }
}

extension Duration {
    /// The duration in seconds, for the formatters that take seconds.
    var timeInterval: TimeInterval {
        Double(components.seconds) + Double(components.attoseconds) / 1e18
    }
}
