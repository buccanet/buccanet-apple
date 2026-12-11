import SwiftUI

/// What a delivery reads as, to VoiceOver and in the Terminal status after a handle.
extension Delivery {
    var label: String {
        switch self {
        case .pending: String(localized: "Sending")
        case .failed: String(localized: "Not sent")
        case .sent: String(localized: "Sent")
        case .delivered: String(localized: "Delivered")
        case .read: String(localized: "Read")
        }
    }
}

/// The foot of a bubble: a timer when the message disappears, a star and a pin when it has them,
/// Edited once its author changed it, the time, and for the person's own the ticks. Each mark has
/// its own place, so none covers the ticks.
struct BubbleMeta: View {
    @Environment(\.theme) private var theme
    let message: ChatMessage
    let time: String
    let ink: Color

    var body: some View {
        HStack(spacing: Space.xs) {
            if message.expiresAtMs != nil {
                Image(systemName: "timer").accessibilityLabel("Disappears")
            }
            if message.starred {
                Image(systemName: "star.fill").accessibilityLabel("Starred").accessibilityIdentifier("starred-mark")
            }
            if message.pinned {
                Image(systemName: "pin.fill").accessibilityLabel("Pinned")
            }
            if message.editedAt != nil && !message.deleted {
                Text("Edited").accessibilityIdentifier("edited-label")
            }
            if !time.isEmpty { Text(time) }
            if let delivery = message.delivery { DeliveryMark(delivery: delivery) }
        }
        .font(theme.level(.small))
        .foregroundStyle(ink)
        .accessibilityElement(children: .combine)
    }
}

/// A clock while the text waits, one tick once the relay took it, two once every other member
/// received it, two in the accent colour once they all read it, a mark when it failed. Every
/// state takes the width of the widest, so a tick that changes never moves the time or the text.
struct DeliveryMark: View {
    @Environment(\.theme) private var theme
    /// A room's own bubble colour brings a read tick colour that stands apart on it.
    @Environment(\.roomLook) private var look
    let delivery: Delivery

    var body: some View {
        ZStack(alignment: .trailing) {
            DoubleTick().hidden()
            mark
        }
        .font(theme.level(.small, .semibold))
        .animation(Motion.micro, value: delivery)
        .accessibilityElement()
        .accessibilityLabel(delivery.label)
    }

    @ViewBuilder
    private var mark: some View {
        switch delivery {
        case .pending: Image(systemName: "clock")
        case .failed: Image(systemName: "exclamationmark.circle.fill").foregroundStyle(theme.palette.error)
        case .sent: Image(systemName: "checkmark")
        case .delivered: DoubleTick()
        case .read: DoubleTick().foregroundStyle(look.readTick(theme.palette))
        }
    }
}

private struct DoubleTick: View {
    var body: some View {
        ZStack(alignment: .leading) {
            Image(systemName: "checkmark")
            Image(systemName: "checkmark").padding(.leading, Space.xs + 1)
        }
    }
}

/// Lays out a bubble's text and its time and ticks. They share the text's last line when the text,
/// laid out beside them, keeps the number of lines it has at full width, as a short "OK" does;
/// otherwise they take a line of their own under it. Both measures come from the rendered text,
/// emoji included.
struct BubbleMetaLayout: Layout {
    var gap: CGFloat = Space.sm

    private struct Arrangement {
        let size: CGSize
        let textWidth: CGFloat
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(proposal.width, subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else { return }
        let arrangement = arrange(bounds.width, subviews)
        subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(width: arrangement.textWidth, height: nil))
        let meta = subviews[1].sizeThatFits(.unspecified)
        subviews[1].place(at: CGPoint(x: bounds.maxX - meta.width, y: bounds.maxY - meta.height), proposal: ProposedViewSize(meta))
    }

    private func arrange(_ width: CGFloat?, _ subviews: Subviews) -> Arrangement {
        guard subviews.count == 2 else { return Arrangement(size: .zero, textWidth: 0) }
        let meta = subviews[1].sizeThatFits(.unspecified)
        let full = subviews[0].sizeThatFits(ProposedViewSize(width: width, height: nil))
        let besideWidth = width.map { max($0 - meta.width - gap, 0) }
        let beside = subviews[0].sizeThatFits(ProposedViewSize(width: besideWidth, height: nil))
        if beside.height <= full.height + 0.5 {
            let size = CGSize(width: beside.width + gap + meta.width, height: max(beside.height, meta.height))
            return Arrangement(size: size, textWidth: beside.width)
        }
        return Arrangement(size: CGSize(width: max(full.width, meta.width), height: full.height + meta.height), textWidth: full.width)
    }
}
