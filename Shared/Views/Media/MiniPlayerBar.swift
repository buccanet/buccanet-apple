import SwiftUI

/// The voice message playing, outside its bubble: who sent it, play and pause, the speed, a thin
/// line of progress, and a cross that stops it. A tap on the name opens the room at the message.
/// It reads the app's one voice player, so it shows the same state in every room.
struct MiniPlayerBar: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    private var player: VoicePlayer { .shared }

    var body: some View {
        if let item = player.current {
            VStack(spacing: 0) {
                HStack(spacing: Space.sm) {
                    Button { player.toggle() } label: {
                        Image(systemName: player.playing ? "pause.fill" : "play.fill")
                            .frame(width: Size.touch, height: Size.touch)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel(player.playing ? "Pause" : "Play")
                    .accessibilityIdentifier("mini-player-toggle")
                    Button { session.show(roomId: item.message.roomId, messageId: item.message.id) } label: {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(item.message.own ? String(localized: "You") : item.message.authorName)
                                .font(theme.level(.secondary, .semibold))
                                .foregroundStyle(theme.palette.ink)
                            Text(verbatim: "\(MediaFormat.duration(player.position)) / \(MediaFormat.duration(player.duration))")
                                .font(theme.level(.meta).monospacedDigit())
                                .foregroundStyle(theme.palette.muted)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .accessibilityHint("Opens the message")
                    .accessibilityIdentifier("mini-player-source")
                    Button { player.cycleRate() } label: {
                        Text(verbatim: player.rate.formatted(.number.precision(.fractionLength(0...1))) + "×")
                            .font(theme.level(.meta, .bold).monospacedDigit())
                            .frame(minWidth: Size.touch, minHeight: Size.touch)
                    }
                    .accessibilityLabel(String(localized: "Speed \(player.rate.formatted())"))
                    Button { player.close() } label: {
                        Image(systemName: "xmark").frame(width: Size.touch, height: Size.touch).contentShape(Rectangle())
                    }
                    .accessibilityLabel("Stop and close")
                    .accessibilityIdentifier("mini-player-close")
                }
                .buttonStyle(.plain)
                .font(theme.level(.body, .semibold))
                .foregroundStyle(theme.palette.ink)
                .padding(.horizontal, Space.sm)
                GeometryReader { geometry in
                    Rectangle().fill(theme.palette.action).frame(width: geometry.size.width * player.progress)
                }
                .frame(height: 2)
            }
            .background(theme.palette.quietFill)
            .transition(.move(edge: .top).combined(with: .opacity))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("mini-player")
        }
    }
}
