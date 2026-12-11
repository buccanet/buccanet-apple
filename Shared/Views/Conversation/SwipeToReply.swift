import SwiftUI

/// A swipe to the right on a bubble answers it, on the iPhone. The bubble follows the finger with
/// growing resistance and an arrow appears; past the threshold one tap of feedback confirms, and
/// letting go answers. A mostly vertical move stays a scroll, and coming back before the threshold
/// changes nothing. The gesture runs beside the scroll view's own, so scrolling never waits on it.
struct SwipeToReply: ViewModifier {
    let enabled: Bool
    let reply: () -> Void
    @State private var offset: CGFloat = 0
    @State private var armed = false

    /// How far the bubble moves before letting go answers.
    private static let threshold: CGFloat = 56

    func body(content: Content) -> some View {
        #if os(iOS)
        content
            .offset(x: offset)
            .background(alignment: .leading) {
                Image(systemName: "arrowshape.turn.up.left.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.secondary)
                    .opacity(Double(min(offset / Self.threshold, 1)))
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
            .onChanged { value in
                let dx = value.translation.width
                // The direction decides once the finger moved: mostly vertical stays a scroll.
                guard dx > 0, abs(dx) > abs(value.translation.height) * 1.5 || offset > 0 else { return }
                offset = dx < Self.threshold ? dx : Self.threshold + (dx - Self.threshold) * 0.25
                armed = offset >= Self.threshold
            }
            .onEnded { _ in
                if armed { reply() }
                armed = false
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { offset = 0 }
            }
    }
}
