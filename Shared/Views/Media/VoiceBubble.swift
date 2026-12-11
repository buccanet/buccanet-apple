import SwiftUI

/// A voice message: play and pause, the waveform that fills as it plays and moves the position
/// where it is touched or dragged, the length or the time played, and the speed once it plays.
/// Everything follows the app's one voice player, so it stays right after leaving the room.
struct VoiceBubble: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let message: ChatMessage
    let attachment: AttachmentView
    private var player: VoicePlayer { .shared }

    private static let bars = 36

    var body: some View {
        let ink = message.own ? theme.palette.onAction : theme.palette.ink
        let current = player.isCurrent(attachment.id)
        HStack(spacing: Space.sm) {
            playButton(ink: ink, current: current)
            VStack(alignment: .leading, spacing: Space.xs / 2) {
                WaveformBars(levels: Waveform.bars(attachment.waveform, count: Self.bars), progress: current ? player.progress : 0, ink: ink)
                    .frame(height: 28)
                    .contentShape(Rectangle())
                    .gesture(scrub)
                    .accessibilityElement()
                    .accessibilityLabel("Position")
                    .accessibilityValue(MediaFormat.duration(current ? player.position : 0))
                HStack {
                    Text(verbatim: MediaFormat.duration(current && player.position > 0 ? player.position : Double(attachment.durationMs ?? 0) / 1000))
                        .font(theme.level(.small).monospacedDigit())
                        .foregroundStyle(ink.opacity(0.75))
                    Spacer()
                    if current { rateButton(ink: ink) }
                }
            }
        }
        .frame(width: AttachmentTile.width)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("voice-message")
    }

    private func playButton(ink: Color, current: Bool) -> some View {
        Button {
            if current { player.toggle() } else { play() }
        } label: {
            ZStack {
                if let status = TransferProgressRing.status(message, attachment, session), !message.own {
                    TransferProgressRing(status: status)
                } else {
                    Image(systemName: current && player.playing ? "pause.fill" : "play.fill")
                        .font(theme.level(.heading))
                        .foregroundStyle(ink)
                }
            }
            .frame(width: Size.touch, height: Size.touch)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(attachment.state == .failed)
        .accessibilityLabel(current && player.playing ? "Pause" : "Play voice message")
        .accessibilityIdentifier("voice-play")
    }

    private func rateButton(ink: Color) -> some View {
        Button { player.cycleRate() } label: {
            Text(verbatim: player.rate.formatted(.number.precision(.fractionLength(0...1))) + "×")
                .font(theme.level(.small, .bold).monospacedDigit())
                .foregroundStyle(ink)
                .padding(.horizontal, Space.sm)
                .padding(.vertical, Space.xs / 2)
                .background(ink.opacity(0.15), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(String(localized: "Speed \(player.rate.formatted())"))
        .accessibilityIdentifier("voice-rate")
    }

    /// Touching the waveform moves the position at once; the player follows.
    private var scrub: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local).onEnded { value in
            let fraction = value.location.x / max(1, AttachmentTile.width - Size.touch - Space.sm)
            Task { await player.seek(to: fraction, of: item, load: load) }
        }
    }

    private var item: ViewerItem { ViewerItem(message: message, attachment: attachment) }

    private func load(_ id: String) async -> Data? { await session.media(id) }

    /// Plays this message, then the voice messages that follow it in a row; the first message of
    /// another kind ends the row.
    private func play() {
        let later = (session.timelines[message.roomId]?.messages ?? []).drop { $0.id != message.id }.dropFirst()
        var next: [ViewerItem] = []
        for following in later where following.system == nil {
            guard let voice = following.attachments.first(where: { $0.kind == .voice }) else { break }
            next.append(ViewerItem(message: following, attachment: voice))
        }
        Task { await player.play(item, next: next, load: load) }
    }
}

/// The bars of a waveform: those already played in full ink, the rest faded.
struct WaveformBars: View {
    let levels: [Double]
    let progress: Double
    let ink: Color

    var body: some View {
        Canvas { context, size in
            let count = max(levels.count, 1)
            let step = size.width / CGFloat(count)
            let bar = max(2, step * 0.55)
            for (index, level) in levels.enumerated() {
                let height = max(bar, size.height * CGFloat(level))
                let rect = CGRect(x: CGFloat(index) * step, y: (size.height - height) / 2, width: bar, height: height)
                let played = Double(index) / Double(count) < progress
                context.fill(Path(roundedRect: rect, cornerRadius: bar / 2), with: .color(played ? ink : ink.opacity(0.35)))
            }
        }
        .animation(.linear(duration: 0.05), value: progress)
    }
}
