import SwiftUI

/// A swipe to the right on a bubble answers it, on the iPhone. The bubble follows the finger with
/// growing resistance and an arrow appears; past the threshold one tap of feedback confirms, and
/// letting go answers. A mostly vertical move stays a scroll, and coming back before the threshold
/// changes nothing. The gesture runs beside the scroll view's own, so scrolling never waits on it.
///
/// The offset lives in gesture state, which the system resets whenever the gesture ends for any
/// reason: the finger lifts, the scroll view takes over, the app leaves the front, or the row goes.
/// The bubble then springs back to its place in a quarter second, without passing it.
struct SwipeToReply: ViewModifier {
    let enabled: Bool
    let reply: () -> Void
    @GestureState(resetTransaction: Transaction(animation: SwipeBack.spring)) private var offset: CGFloat = 0

    func body(content: Content) -> some View {
        #if os(iOS)
        let armed = SwipeBack.armed(offset)
        content
            .offset(x: offset)
            .background(alignment: .leading) {
                Image(systemName: "arrowshape.turn.up.left.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.secondary)
                    .opacity(Double(min(offset / SwipeBack.threshold, 1)))
                    .scaleEffect(armed ? 1.15 : 0.8)
                    .padding(.leading, Space.xs)
                    .accessibilityHidden(true)
            }
            .simultaneousGesture(drag, isEnabled: enabled)
            .sensoryFeedback(.impact(weight: .light), trigger: armed) { _, now in now }
        #else
        content
        #endif
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 16)
            .updating($offset) { value, offset, _ in
                offset = SwipeBack.offset(dx: value.translation.width, dy: value.translation.height, current: offset)
            }
            .onEnded { value in
                // A gesture the scroll view took over or the system cancelled ends without this call.
                if SwipeBack.answers(dx: value.translation.width, dy: value.translation.height) { reply() }
            }
    }
}

/// Where a swiped bubble sits, and how it goes back.
enum SwipeBack {
    /// How far the bubble moves before letting go answers.
    static let threshold: CGFloat = 56
    /// About a quarter second, with no bounce, so the bubble never passes its place.
    static let spring = Animation.spring(duration: 0.25, bounce: 0)

    /// The bubble's offset for a finger moved by `dx`, `dy`: nothing for a move mostly vertical
    /// before the bubble moved, full travel up to the threshold, then a quarter of the rest.
    static func offset(dx: CGFloat, dy: CGFloat, current: CGFloat) -> CGFloat {
        guard dx > 0, abs(dx) > abs(dy) * 1.5 || current > 0 else { return current > 0 ? max(dx, 0) : 0 }
        return dx < threshold ? dx : threshold + (dx - threshold) * 0.25
    }

    static func armed(_ offset: CGFloat) -> Bool {
        offset >= threshold
    }

    /// Letting go answers when the finger ended past the threshold, moving mostly sideways.
    static func answers(dx: CGFloat, dy: CGFloat) -> Bool {
        dx >= threshold && dx > abs(dy)
    }
}
