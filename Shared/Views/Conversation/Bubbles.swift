import SwiftUI

private let avatarSize: CGFloat = 36
private let avatarGap: CGFloat = 10
private let bubbleRadius: CGFloat = 18
private let tailRadius: CGFloat = 6

/// Space above a message: tight inside a run, wider where another sender starts.
func gapAbove(firstInRun: Bool) -> CGFloat { firstInRun ? 14 : 2 }

/// A bubble keeps its round corners, except a smaller one on the sender's side under the last of a run.
private func bubbleShape(own: Bool, lastInRun: Bool) -> UnevenRoundedRectangle {
    let tail = lastInRun ? tailRadius : bubbleRadius
    return UnevenRoundedRectangle(
        topLeadingRadius: bubbleRadius,
        bottomLeadingRadius: own ? bubbleRadius : tail,
        bottomTrailingRadius: own ? tail : bubbleRadius,
        topTrailingRadius: bubbleRadius,
        style: .continuous
    )
}

/// A message in the Everyday preset: mine on the right in green, the others on the left beside their avatar.
struct EverydayMessage: View {
    @Environment(\.theme) private var theme
    let row: MessageRow
    let readUpTo: UInt64
    /// The author's face, with the photo their member record carries.
    let face: Face

    var body: some View {
        let message = row.message
        let time = message.shared ? "Shared" : MessageTime.clock(message.at, twentyFour: false)
        if message.own {
            OwnBubble(text: message.text, time: time, delivery: message.seq <= readUpTo ? .read : .sent, lastInRun: row.lastInRun)
                .padding(.top, gapAbove(firstInRun: row.firstInRun))
        } else {
            HStack(alignment: .top, spacing: avatarGap) {
                if row.firstInRun {
                    Avatar(face: face, size: avatarSize)
                } else {
                    Color.clear.frame(width: avatarSize, height: 1)
                }
                VStack(alignment: .leading, spacing: 4) {
                    if row.firstInRun { AuthorLine(name: message.authorName, agent: message.authorKind == .agent) }
                    theirBubble(message, time: time)
                }
                Spacer(minLength: 40)
            }
            .padding(.top, gapAbove(firstInRun: row.firstInRun))
        }
    }

    private func theirBubble(_ message: ChatMessage, time: String) -> some View {
        let palette = theme.palette
        return BubbleStack {
            BubbleText(text: message.text, ink: palette.ink, unreadable: message.unreadable)
            Text(time).font(theme.font(.caption2)).foregroundStyle(palette.muted)
        }
        .padding(.leading, 14).padding(.trailing, 12).padding(.top, 8).padding(.bottom, 6)
        .background(message.authorKind == .agent ? palette.agentBubble : palette.theirBubble, in: bubbleShape(own: false, lastInRun: row.lastInRun))
    }
}

/// Where my text is: on its way, taken by the relay, or read by someone else.
enum Delivery {
    case sending, sent, read

    var label: String {
        switch self {
        case .sending: "Sending"
        case .sent: "Sent"
        case .read: "Read"
        }
    }
}

/// My bubble: green on the right with its time and ticks, never my avatar or my name.
struct OwnBubble: View {
    @Environment(\.theme) private var theme
    let text: String
    let time: String
    let delivery: Delivery
    let lastInRun: Bool

    var body: some View {
        let palette = theme.palette
        HStack {
            Spacer(minLength: 56)
            BubbleStack {
                BubbleText(text: text, ink: palette.onAction, unreadable: false)
                HStack(spacing: 4) {
                    if !time.isEmpty { Text(time).font(theme.font(.caption2)) }
                    DeliveryMark(delivery: delivery)
                }
                .foregroundStyle(palette.ownMeta)
            }
            .padding(.leading, 14).padding(.trailing, 12).padding(.top, 8).padding(.bottom, 6)
            .background(palette.action, in: bubbleShape(own: true, lastInRun: lastInRun))
        }
    }
}

/// One tick when the relay took the text, two once someone read it, a clock while it travels.
private struct DeliveryMark: View {
    @Environment(\.theme) private var theme
    let delivery: Delivery

    var body: some View {
        Group {
            switch delivery {
            case .sending:
                Image(systemName: "clock")
            case .sent:
                Image(systemName: "checkmark")
            case .read:
                ZStack(alignment: .leading) {
                    Image(systemName: "checkmark")
                    Image(systemName: "checkmark").padding(.leading, 5)
                }
            }
        }
        .font(theme.font(.caption2, .semibold))
        .accessibilityElement()
        .accessibilityLabel(delivery.label)
    }
}

/// The text of a bubble. A message this device could not decrypt reads as a dimmed notice.
private struct BubbleText: View {
    @Environment(\.theme) private var theme
    let text: String
    let ink: Color
    let unreadable: Bool

    var body: some View {
        Text(text)
            .font(theme.font(.body))
            .italic(unreadable)
            .foregroundStyle(unreadable ? theme.palette.muted : ink)
            .multilineTextAlignment(.leading)
            .textSelection(.enabled)
    }
}

private struct AuthorLine: View {
    @Environment(\.theme) private var theme
    let name: String
    let agent: Bool

    var body: some View {
        HStack(spacing: 6) {
            Text(name)
                .font(theme.font(.subheadline, .semibold))
                .foregroundStyle(agent ? theme.palette.agentInk : theme.palette.ink)
                .lineLimit(1)
            if agent { AiLabel() }
        }
    }
}

/// An agent at work or someone typing, at the foot of the conversation.
struct EverydayLiveLine: View {
    @Environment(\.theme) private var theme
    let member: LiveMember

    var body: some View {
        let palette = theme.palette
        let agent = member.kind == .agent
        let ink = agent ? palette.agentInk : palette.muted
        HStack(spacing: avatarSize - 28 + avatarGap) {
            Avatar(face: member.face, size: 28)
            HStack(spacing: 8) {
                ProgressView().controlSize(.mini).tint(ink)
                Text(member.status).font(theme.font(.subheadline, .medium)).foregroundStyle(ink).lineLimit(2)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(agent ? palette.agentBubble : palette.theirBubble, in: Capsule())
            Spacer(minLength: 0)
        }
        .padding(.top, 10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(member.spoken)
    }
}

/// Lays out a bubble's text at its leading edge and its time at its trailing edge, as wide as the
/// wider of the two.
struct BubbleStack: Layout {
    var spacing: CGFloat = 2

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil)) }
        let height = sizes.map(\.height).reduce(0, +) + spacing * CGFloat(max(sizes.count - 1, 0))
        return CGSize(width: sizes.map(\.width).max() ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for (index, subview) in subviews.enumerated() {
            let size = subview.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            let x = index == subviews.count - 1 && index > 0 ? bounds.maxX - size.width : bounds.minX
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            y += size.height + spacing
        }
    }
}
