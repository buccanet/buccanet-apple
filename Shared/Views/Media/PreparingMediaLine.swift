import SwiftUI

/// Above the composer while picked media is prepared: how many items are on their way into the
/// outbox. The composer stays usable meanwhile.
struct PreparingMediaLine: View {
    @Environment(\.theme) private var theme
    let roomId: String

    var body: some View {
        if let count = MediaQueue.shared.preparing[roomId] {
            HStack(spacing: Space.sm) {
                ProgressView().controlSize(.small)
                Text("Preparing \(count) items").font(theme.level(.meta)).foregroundStyle(theme.palette.muted)
                Spacer()
            }
            .padding(.horizontal, Space.lg)
            .padding(.top, Space.xs)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("media-preparing")
        }
    }
}
