@preconcurrency import AVFoundation
import Foundation
import Observation

/// Records a voice message in AAC: the composer starts it while the microphone is held, locks
/// it for hands free recording, pauses and resumes it, and stops it into a preview or sends it.
/// Levels come from the recorder's own metering, so the live waveform is the sound captured.
@MainActor
@Observable
final class VoiceRecorder {
    enum Phase: Equatable {
        case idle
        case recording
        case paused
        /// Stopped and waiting for Send or Delete, with the file and its length.
        case preview(URL, Duration)
    }

    enum Permission {
        case granted
        /// The system just asked; the person holds again once they answered.
        case asked
        case denied
    }

    private(set) var phase: Phase = .idle
    /// True once the person slid up to the lock: releasing no longer sends.
    var locked = false
    /// Every level measured since the start, from 0 to 1, oldest first.
    private(set) var levels: [Float] = []
    /// The length captured, paused stretches left out.
    private(set) var elapsed: Duration = .zero

    @ObservationIgnored private var recorder: AVAudioRecorder?
    @ObservationIgnored private var meter: Timer?
    @ObservationIgnored private var interruption: NSObjectProtocol?

    /// How often the level is read for the waveform.
    private static let meterInterval = 0.05

    var active: Bool { phase != .idle }

    /// Asks for the microphone the first time the person holds the button.
    func permission() async -> Permission {
        #if os(iOS)
        switch AVAudioApplication.shared.recordPermission {
        case .granted: return .granted
        case .denied: return .denied
        default:
            _ = await AVAudioApplication.requestRecordPermission()
            return .asked
        }
        #else
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: return .granted
        case .notDetermined:
            _ = await AVCaptureDevice.requestAccess(for: .audio)
            return .asked
        default: return .denied
        }
        #endif
    }

    /// Starts at once on a fresh file; false when the microphone could not start.
    func start() -> Bool {
        guard phase == .idle else { return false }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("voice-\(UUID().uuidString).m4a")
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 32_000,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
        ]
        do {
            try Self.activateSession()
            let recorder = try AVAudioRecorder(url: file, settings: settings)
            recorder.isMeteringEnabled = true
            guard recorder.record() else { return false }
            self.recorder = recorder
        } catch {
            return false
        }
        levels = []
        elapsed = .zero
        locked = false
        phase = .recording
        startMetering()
        watchInterruptions()
        return true
    }

    /// Pausing adds no silence: the recorder appends to the same file once resumed.
    func pause() {
        guard phase == .recording else { return }
        recorder?.pause()
        phase = .paused
    }

    func resume() {
        guard phase == .paused, recorder?.record() == true else { return }
        phase = .recording
    }

    /// Stops into the preview, where the person listens before sending.
    func stopForPreview() {
        guard let file = finish() else { return }
        phase = .preview(file, elapsed)
    }

    /// Stops and hands back the recording to send: the file, its length and its waveform. A
    /// recording under half a second is dropped, as a tap on the button would make one.
    func stop() -> (file: URL, duration: Duration, waveform: Data)? {
        let file: URL?
        if case let .preview(kept, _) = phase { file = kept } else { file = finish() }
        defer { reset() }
        guard let file, elapsed >= .milliseconds(500) else {
            file.map { try? FileManager.default.removeItem(at: $0) }
            return nil
        }
        return (file, elapsed, Waveform.sample(levels))
    }

    /// A room's voice draft comes back as a preview, ready to listen to, send or delete.
    func restore(_ draft: VoiceDrafts.Draft) {
        guard phase == .idle else { return }
        levels = draft.levels
        elapsed = draft.duration
        phase = .preview(draft.file, draft.duration)
    }

    /// Stops what is recorded or waiting and hands it over as a draft, keeping its file; nil when
    /// nothing worth keeping was recorded.
    func keepAsDraft() -> VoiceDrafts.Draft? {
        let file: URL? = if case let .preview(kept, _) = phase { kept } else { finish() }
        let draft = file.map { VoiceDrafts.Draft(file: $0, duration: elapsed, levels: levels) }
        reset()
        guard let draft, draft.duration >= .milliseconds(500) else {
            draft.map { try? FileManager.default.removeItem(at: $0.file) }
            return nil
        }
        return draft
    }

    /// Drops the recording and its file.
    func cancel() {
        let file: URL? = if case let .preview(kept, _) = phase { kept } else { finish() }
        file.map { try? FileManager.default.removeItem(at: $0) }
        reset()
    }

    private func finish() -> URL? {
        guard let recorder else { return nil }
        elapsed = .seconds(recorder.currentTime)
        recorder.stop()
        stopMetering()
        return recorder.url
    }

    private func reset() {
        recorder = nil
        stopMetering()
        phase = .idle
        locked = false
        levels = []
        if let interruption { NotificationCenter.default.removeObserver(interruption) }
        interruption = nil
    }

    private func startMetering() {
        meter = Timer.scheduledTimer(withTimeInterval: Self.meterInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.measure() }
        }
    }

    private func stopMetering() {
        meter?.invalidate()
        meter = nil
    }

    private func measure() {
        guard let recorder, phase == .recording else { return }
        recorder.updateMeters()
        levels.append(Waveform.level(decibels: recorder.averagePower(forChannel: 0)))
        elapsed = .seconds(recorder.currentTime)
    }

    /// A call or another app taking the microphone pauses the recording and locks it, so the
    /// person finds it paused with its controls, and nothing counts the time it could not hear.
    private func watchInterruptions() {
        #if os(iOS)
        interruption = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] note in
            let began = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init) == .began
            MainActor.assumeIsolated {
                guard began, let self else { return }
                self.locked = true
                self.pause()
            }
        }
        #endif
    }

    static func activateSession() throws {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothHFP])
        try session.setActive(true)
        #endif
    }
}
