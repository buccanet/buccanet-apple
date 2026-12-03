import SwiftUI

/// The people asking to join this room, pinned over the top of the conversation. Two cards at
/// most; the rest wait in People, which the last line opens. A card put away with its close button
/// stays hidden until the next launch, and its request stays in People and in the room list.
struct JoinRequestCards: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let waiting: [PendingJoin]
    let showPeople: () -> Void

    private let shown = 2

    var body: some View {
        let cards = waiting.filter { !session.hiddenJoinCards.contains($0.requestId) }
        if !cards.isEmpty {
            VStack(spacing: 8) {
                ForEach(cards.prefix(shown), id: \.requestId) { request in
                    if theme.terminal { TerminalJoinLine(request: request) } else { JoinCard(request: request) }
                }
                if cards.count > shown {
                    Button("\(cards.count - shown) more waiting to join", action: showPeople)
                        .font(theme.font(.subheadline, .semibold))
                        .accessibilityIdentifier("join-waiting")
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 6)
            .padding(.bottom, PinnedBand.fade)
            .background { PinnedBand() }
        }
    }
}

/// The surface under the pinned cards. It runs on past them and fades out, so a message scrolling
/// up blurs into it before it slides under a card: a material in Everyday, the ground in Terminal.
private struct PinnedBand: View {
    @Environment(\.theme) private var theme
    static let fade: CGFloat = 22

    var body: some View {
        Rectangle()
            .fill(theme.terminal ? AnyShapeStyle(theme.palette.ground) : AnyShapeStyle(.regularMaterial))
            .mask {
                VStack(spacing: 0) {
                    Rectangle()
                    LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: Self.fade)
                }
            }
            .ignoresSafeArea(edges: .horizontal)
            .allowsHitTesting(false)
    }
}

private struct JoinCard: View {
    @Environment(\.theme) private var theme
    let request: PendingJoin

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 12) {
                Avatar(face: Face(request), size: 44)
                JoinContext(request: request, emphasis: true)
                HideCardButton(request: request)
            }
            JoinAnswers(request: request).frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.leading, 14)
        .padding(.trailing, 6)
        .padding(.vertical, 12)
        .background(theme.palette.joinCard, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.1), radius: 10, y: 3)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("join-request")
    }
}

private struct TerminalJoinLine: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let request: PendingJoin

    var body: some View {
        let palette = theme.palette
        let shape = RoundedRectangle(cornerRadius: 4)
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: "person.badge.plus").foregroundStyle(palette.action)
                VStack(alignment: .leading, spacing: 2) {
                    Text(line).font(theme.font(.body)).foregroundStyle(palette.ink)
                    Text("# " + session.waitingLine(request).lowercased()).font(theme.font(.subheadline)).foregroundStyle(palette.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                HideCardButton(request: request)
            }
            JoinAnswers(request: request).padding(.leading, 30)
        }
        .padding(.leading, 12)
        .padding(.trailing, 4)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.joinCard, in: shape)
        .overlay { shape.strokeBorder(palette.action.opacity(0.5), lineWidth: 1) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("join-request")
    }

    private var line: AttributedString {
        var handle = AttributedString(ConversationModel.handle(request.name))
        handle.foregroundColor = theme.palette.action
        handle.font = theme.font(.body, .bold)
        return handle + AttributedString(" wants to join")
    }
}

/// Puts a card away for this launch, with a 44 point target around a small cross.
private struct HideCardButton: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let request: PendingJoin

    var body: some View {
        Button {
            withAnimation(.easeOut(duration: 0.2)) { session.hideJoinCard(request) }
        } label: {
            Image(systemName: "xmark")
                .font(theme.font(.footnote, .semibold))
                .foregroundStyle(theme.palette.muted)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.vertical, -10)
        .accessibilityLabel("Hide this request")
        .accessibilityHint("It stays in People until you answer it")
        .accessibilityIdentifier("hide-join-request")
    }
}
