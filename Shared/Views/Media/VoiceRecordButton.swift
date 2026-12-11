import SwiftUI

/// The microphone of an empty composer. Holding it records; sliding left past the cancel mark
/// drops the recording, sliding up past the lock keeps it going hands free, and letting go sends
/// it unless it was locked or dropped. The first hold asks for the microphone and records nothing.
struct VoiceRecordButton: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let recorder: VoiceRecorder
    let roomId: String
    let replyTo: String?
    /// Where the finger went since the press, while it holds.
    @State private var travel: CGSize = .zero
    @State private var holding = false
    @State private var asking = false

    /// How far left cancels, and how far up locks.
    static let cancelDistance: CGFloat = 110
    static let lockDistance: CGFloat = 80

    var body: some View {
        let recording = recorder.phase == .recording && !recorder.locked
        Image(systemName: "mic.fill")
            .font(theme.level(.body, .semibold))
            .foregroundStyle(recording ? theme.palette.onAction : theme.palette.ink)
            .frame(width: Size.touch, height: Size.touch)
            .background(recording ? theme.palette.action : theme.palette.quietFill, in: Circle())
            .scaleEffect(recording ? 1.35 : 1)
            .offset(x: recording ? min(0, travel.width) : 0)
            .overlay(alignment: .top) { if recording { LockHint(progress: -travel.height / Self.lockDistance) } }
            .animation(Motion.micro, value: recording)
            .contentShape(Circle())
            .gesture(hold)
            .sensoryFeedback(.impact(weight: .medium), trigger: recorder.phase == .recording)
            .sensoryFeedback(.success, trigger: recorder.locked)
            .accessibilityLabel("Hold to record a voice message")
            .accessibilityIdentifier("composer-mic")
            .accessibilityAction(named: "Record hands free") { Task { await begin(locked: true) } }
    }

    private var hold: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if !holding {
                    holding = true
                    Task { await begin(locked: false) }
                }
                travel = value.translation
                guard recorder.phase == .recording, !recorder.locked else { return }
                if value.translation.width < -Self.cancelDistance {
                    recorder.cancel()
                } else if value.translation.height < -Self.lockDistance {
                    recorder.locked = true
                }
            }
            .onEnded { _ in
                holding = false
                travel = .zero
                guard recorder.phase == .recording, !recorder.locked else { return }
                VoiceSending.send(recorder, roomId: roomId, replyTo: replyTo, session: session)
            }
    }

    /// Starts recording at once when the microphone is allowed; otherwise asks, or says where to
    /// allow it, and records nothing.
    private func begin(locked: Bool) async {
        guard !recorder.active, !asking else { return }
        asking = true
        defer { asking = false }
        switch await recorder.permission() {
        case .granted:
            // The finger may have lifted while the system answered.
            guard holding || locked else { return }
            if recorder.start() {
                recorder.locked = locked
            } else {
                session.notice = String(localized: "The microphone could not start.")
            }
        case .asked:
            holding = false
        case .denied:
            holding = false
            session.notice = VoiceSending.deniedNotice
        }
    }
}

/// The padlock that rises above the held microphone, closer to locking as the finger moves up.
private struct LockHint: View {
    @Environment(\.theme) private var theme
    let progress: CGFloat

    var body: some View {
        VStack(spacing: Space.xs) {
            Image(systemName: progress >= 1 ? "lock.fill" : "lock.open")
            Image(systemName: "chevron.up")
        }
        .font(theme.level(.meta, .semibold))
        .foregroundStyle(theme.palette.ink)
        .padding(Space.sm)
        .background(theme.palette.ground, in: Capsule())
        .overlay(Capsule().strokeBorder(theme.palette.separator))
        .offset(y: -Size.touch * 1.6 - max(0, min(1, progress)) * Space.lg)
        .accessibilityHidden(true)
    }
}

/// Sends a finished recording as a voice message.
@MainActor
enum VoiceSending {
    static var deniedNotice: String {
        #if os(iOS)
        String(localized: "Buccanet can't use the microphone. Allow it in Settings, under Privacy, Microphone.")
        #else
        String(localized: "Buccanet can't use the microphone. Allow it in System Settings, under Privacy and Security, Microphone.")
        #endif
    }

    static func send(_ recorder: VoiceRecorder, roomId: String, replyTo: String?, session: Session) {
        guard let recording = recorder.stop() else { return }
        Task {
            defer { try? FileManager.default.removeItem(at: recording.file) }
            let bytes = try? Data(contentsOf: recording.file)
            // The draft's file is the recording itself, so it goes once its bytes are read.
            VoiceDrafts.shared.remove(roomId)
            guard let bytes else { return }
            let ms = UInt64(recording.duration.timeInterval * 1000)
            let draft = AttachmentDraft(
                kind: .voice, mime: "audio/mp4", name: String(localized: "Voice message") + ".m4a", bytes: bytes,
                width: nil, height: nil, durationMs: ms, waveform: recording.waveform, thumbnail: Data()
            )
            _ = await session.queue([draft], caption: "", to: roomId, replyTo: replyTo)
        }
    }
}
