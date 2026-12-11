@preconcurrency import AVFoundation
import Foundation
#if os(iOS)
import UIKit
#endif

/// Where the sound of a voice message goes. On the iPhone the proximity sensor turns on while a
/// message plays: near the ear the sound moves to the earpiece and the screen goes dark, away
/// from it the speaker takes it back. Headphones and Bluetooth keep the sound whatever the sensor
/// says, since the system routes to them first. A call or another app's sound pauses playback.
extension VoicePlayer {
    func watch() {
        guard observers.isEmpty else { return }
        #if os(iOS)
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: UIDevice.proximityStateDidChangeNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { try? VoicePlayer.playbackSession(earpiece: UIDevice.current.proximityState) }
        })
        observers.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let began = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init) == .began
            MainActor.assumeIsolated { if began { self?.pause() } }
        })
        #endif
    }

    func setProximity(_ on: Bool) {
        #if os(iOS)
        UIDevice.current.isProximityMonitoringEnabled = on
        #endif
    }

    /// Speaker or earpiece on the iPhone; the Mac plays through its output as set.
    static func playbackSession(earpiece: Bool) throws {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        if earpiece {
            try session.setCategory(.playAndRecord, mode: .voiceChat)
            try session.overrideOutputAudioPort(.none)
        } else {
            try session.setCategory(.playback, mode: .spokenAudio)
        }
        try session.setActive(true)
        #endif
    }
}
