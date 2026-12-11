import SwiftUI

/// The messages pinned in the room, in a bar under the header: it shows one pin, and a tap jumps
/// to it and moves on to the next, so repeated taps go through every pin. Bars on its leading edge
/// count the pins and mark the one shown.
struct PinnedBar: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let room: RoomInfo
    let jump: (String) -> Void
    @State private var index = 0

    private var pins: [Quote] {
        (session.rooms.first { $0.roomId == room.roomId } ?? room).pinned
    }

    var body: some View {
        let pins = self.pins
        if !pins.isEmpty {
            let shown = pins[min(index, pins.count - 1)]
            Button {
                jump(shown.id)
                index = (min(index, pins.count - 1) + 1) % pins.count
            } label: {
                HStack(spacing: Space.md) {
                    PinTicks(count: pins.count, current: min(index, pins.count - 1))
                    Image(systemName: "pin.fill").foregroundStyle(theme.palette.tint)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(pins.count == 1 ? String(localized: "Pinned message") : String(localized: "Pinned message \(min(index, pins.count - 1) + 1) of \(pins.count)"))
                            .font(theme.level(.small, .semibold))
                            .foregroundStyle(theme.palette.tint)
                        Text(shown.deleted ? AttributedString(String(localized: "This message was deleted")) : MessageFormatting.attributed("\(shown.authorName): \(shown.excerpt)"))
                            .font(theme.level(.secondary))
                            .foregroundStyle(theme.palette.ink)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, Space.lg)
                .padding(.vertical, Space.sm)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(theme.palette.ground)
                .overlay(alignment: .bottom) { Rectangle().fill(theme.palette.separator).frame(height: 1) }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("pinned-bar")
            .accessibilityHint("Shows the pinned message, then the next one")
        }
    }
}

/// One short bar per pin, the one shown in the accent colour.
private struct PinTicks: View {
    @Environment(\.theme) private var theme
    let count: Int
    let current: Int

    var body: some View {
        VStack(spacing: 2) {
            ForEach(0..<min(count, 4), id: \.self) { tick in
                Capsule()
                    .fill(tick == min(current, 3) ? theme.palette.tint : theme.palette.separator)
                    .frame(width: 3)
            }
        }
        .frame(height: 32)
        .accessibilityHidden(true)
    }
}
