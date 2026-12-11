import SwiftUI
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// What a message's menu can do, handed down from the conversation.
struct MessageCommands {
    let report: (ReportTarget) -> Void
    let retry: (ChatMessage) -> Void
    let discard: (ChatMessage) -> Void
}

/// The menu of a message, from a long press on the iPhone or a secondary click on the Mac: Copy
/// for every message, Retry and Discard for a text that failed, Report for someone else's. On the
/// Mac the row under the pointer shows a quiet ground, so the menu has a visible target.
struct MessageMenu: ViewModifier {
    @Environment(\.theme) private var theme
    let message: ChatMessage
    let report: ReportTarget?
    let actions: MessageCommands
    @State private var hovered = false

    func body(content: Content) -> some View {
        content
            #if os(macOS)
            .background(
                theme.palette.quietFill.opacity(hovered ? 0.5 : 0),
                in: RoundedRectangle(cornerRadius: theme.terminal ? Radius.terminal : Radius.tail)
            )
            .onHover { hovered = $0 }
            #endif
            .contextMenu { menu }
    }

    @ViewBuilder
    private var menu: some View {
        Button("Copy", systemImage: "doc.on.doc") { Self.copy(message.text) }
            .accessibilityIdentifier("copy-message-action")
        if message.delivery == .failed {
            Button("Retry", systemImage: "arrow.clockwise") { actions.retry(message) }
                .accessibilityIdentifier("retry-message-action")
            Button("Discard", systemImage: "trash", role: .destructive) { actions.discard(message) }
                .accessibilityIdentifier("discard-message-action")
        }
        if let report {
            Button("Report message", systemImage: "exclamationmark.bubble") { actions.report(report) }
                .accessibilityIdentifier("report-message-action")
        }
    }

    static func copy(_ text: String) {
        #if os(iOS)
        UIPasteboard.general.string = text
        #else
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #endif
    }
}

/// The mark beside a text that failed: a tap offers Retry and Discard, and the text stays.
struct FailedMarker: View {
    @Environment(\.theme) private var theme
    let message: ChatMessage
    let actions: MessageCommands

    var body: some View {
        Menu {
            if let failure = message.failure { Text(failure) }
            Button("Retry", systemImage: "arrow.clockwise") { actions.retry(message) }
                .accessibilityIdentifier("retry-message")
            Button("Discard", systemImage: "trash", role: .destructive) { actions.discard(message) }
                .accessibilityIdentifier("discard-message")
        } label: {
            Image(systemName: "exclamationmark.circle.fill")
                .font(theme.level(.heading))
                .foregroundStyle(theme.palette.error)
                .frame(width: Size.touch, height: Size.touch)
                .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("Not sent. Retry or discard")
        .accessibilityIdentifier("failed-message")
    }
}
