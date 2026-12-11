import AVKit
import SwiftUI

/// The room's photos and videos, full screen, opening at the one tapped: the picture already on
/// screen shows at once and the full image replaces it. Pinch or double tap to zoom, swipe to the
/// next one, swipe down to close. Share and Save act on the one shown.
struct MediaViewer: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    let roomId: String
    let start: ViewerItem
    @State private var items: [ViewerItem] = []
    @State private var selection: String?
    @State private var drag: CGSize = .zero
    @State private var zoomed = false
    @State private var file: URL?

    /// How far a drag down goes before the viewer closes.
    private static let closeDistance: CGFloat = 120

    var body: some View {
        ZStack {
            Color.black.opacity(1 - min(0.6, abs(drag.height) / 400)).ignoresSafeArea()
            pages
                .offset(y: drag.height)
                .scaleEffect(1 - min(0.25, abs(drag.height) / 1200))
                .simultaneousGesture(zoomed ? nil : closing)
        }
        .overlay(alignment: .top) { bar.opacity(drag == .zero ? 1 : 0) }
        .onAppear {
            items = session.visualMedia(in: roomId)
            if !items.contains(start) { items.insert(start, at: 0) }
            selection = start.id
        }
        .task(id: selection) { await prepareFile() }
        #if os(macOS)
        .onKeyPress(.leftArrow) { step(-1) }
        .onKeyPress(.rightArrow) { step(1) }
        .onKeyPress(.escape) { dismiss(); return .handled }
        #endif
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("media-viewer")
    }

    @ViewBuilder
    private var pages: some View {
        #if os(iOS)
        TabView(selection: $selection) {
            ForEach(items) { item in
                ViewerPage(item: item, zoomed: $zoomed).tag(Optional(item.id))
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .ignoresSafeArea()
        #else
        if let current {
            ViewerPage(item: current, zoomed: $zoomed).id(current.id)
        }
        #endif
    }

    private var current: ViewerItem? { items.first { $0.id == selection } }

    private var bar: some View {
        HStack(spacing: Space.md) {
            ViewerButton(symbol: "xmark", label: "Close") { dismiss() }
                .accessibilityIdentifier("viewer-close")
            if let current {
                VStack(alignment: .leading, spacing: 0) {
                    Text(current.message.own ? String(localized: "You") : current.message.authorName).font(theme.level(.heading))
                    Text(MessageTime.date(current.message.at)?.formatted(date: .abbreviated, time: .shortened) ?? "").font(theme.level(.meta))
                }
                .foregroundStyle(.white)
            }
            Spacer()
            #if os(macOS)
            ViewerButton(symbol: "chevron.left", label: "Previous") { _ = step(-1) }.disabled(index == 0)
            ViewerButton(symbol: "chevron.right", label: "Next") { _ = step(1) }.disabled(index == items.count - 1)
            #endif
            if let file {
                ShareLink(item: file) { ViewerSymbol(symbol: "square.and.arrow.up") }
                    .accessibilityLabel("Share")
                    .accessibilityIdentifier("viewer-share")
                MediaSaveButton(file: file, video: current?.attachment.kind == .video)
            }
        }
        .padding(.horizontal, Space.lg)
        .padding(.vertical, Space.sm)
        .background(LinearGradient(colors: [.black.opacity(0.6), .clear], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
    }

    private var index: Int { items.firstIndex { $0.id == selection } ?? 0 }

    @discardableResult
    private func step(_ by: Int) -> KeyPress.Result {
        let next = index + by
        guard items.indices.contains(next) else { return .ignored }
        selection = items[next].id
        return .handled
    }

    /// Dragging down while the picture is at its normal size pulls it away; far enough closes it,
    /// short of that it springs back.
    private var closing: some Gesture {
        DragGesture(minimumDistance: 20)
            .onChanged { value in
                guard abs(value.translation.height) > abs(value.translation.width) else { return }
                drag = CGSize(width: 0, height: value.translation.height)
            }
            .onEnded { value in
                if abs(value.translation.height) > Self.closeDistance {
                    dismiss()
                } else {
                    withAnimation(Motion.context) { drag = .zero }
                }
            }
    }

    /// The bytes of the item shown, as a file to share or save.
    private func prepareFile() async {
        file = nil
        guard let current, let bytes = await session.media(current.attachment.id) else { return }
        file = try? MediaCache.file(for: current.attachment, bytes: bytes)
    }
}

/// A round button on the viewer's dark ground.
struct ViewerButton: View {
    let symbol: String
    let label: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) { ViewerSymbol(symbol: symbol) }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
    }
}

struct ViewerSymbol: View {
    @Environment(\.theme) private var theme
    let symbol: String

    var body: some View {
        Image(systemName: symbol)
            .font(theme.level(.heading))
            .foregroundStyle(.white)
            .frame(width: Size.touch, height: Size.touch)
            .background(.white.opacity(0.15), in: Circle())
            .contentShape(Circle())
    }
}
