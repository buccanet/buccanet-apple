#if os(macOS)
import AppKit
import SwiftUI

/// The Mac composer's text: an AppKit text view, so Return sends and Shift Return or Option
/// Return start a new line, as Mac chat apps do. Return while an input method composes, as when
/// typing Japanese, confirms the composition and never sends. The field grows with its lines up
/// to `maxLines`, then scrolls. A change from outside, such as the field emptied after a send,
/// replaces the text; the person's own typing never does, so the cursor and selection stay put.
struct MacComposerField: NSViewRepresentable {
    @Environment(\.theme) private var theme
    /// Takes files and images pasted into the field to the attachment preview.
    @Environment(\.offerMedia) private var offerMedia
    @Binding var text: String
    let maxLines: Int
    let send: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = PastingTextView.scrollableTextView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = false
        scroll.autohidesScrollers = true
        guard let view = scroll.documentView as? NSTextView else { return scroll }
        view.delegate = context.coordinator
        view.drawsBackground = false
        view.isRichText = false
        view.allowsUndo = true
        view.textContainerInset = .zero
        view.textContainer?.lineFragmentPadding = 0
        view.setAccessibilityIdentifier("composer")
        view.setAccessibilityLabel(String(localized: "Message"))
        view.string = text
        style(view)
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.field = self
        guard let view = scroll.documentView as? NSTextView else { return }
        (view as? PastingTextView)?.offerMedia = offerMedia
        if view.string != text && !view.hasMarkedText() {
            view.string = text
            view.setSelectedRange(NSRange(location: (text as NSString).length, length: 0))
        }
        style(view)
        // Text set from outside, as an emoji from the panel, lays out in the width the field has.
        Self.fitContainer(of: view)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView scroll: NSScrollView, context: Context) -> CGSize? {
        guard let view = scroll.documentView as? NSTextView else { return nil }
        let width = proposal.width ?? 240
        return CGSize(width: width, height: Self.height(of: view, width: width, font: theme.nsFont(.body), maxLines: maxLines))
    }

    /// The height the text takes at `width`, up to `maxLines` lines. SwiftUI measures at several
    /// widths, 0 among them, so the container the field draws with keeps its own width: laid out
    /// in no width, the text and its emoji would not show while the caret still moved.
    @MainActor static func height(of view: NSTextView, width: CGFloat, font: NSFont, maxLines: Int) -> CGFloat {
        guard let container = view.textContainer, let layout = view.layoutManager else { return 0 }
        defer { fitContainer(of: view) }
        container.containerSize = NSSize(width: width, height: .greatestFiniteMagnitude)
        layout.ensureLayout(for: container)
        let line = layout.defaultLineHeight(for: font)
        let used = max(layout.usedRect(for: container).height, line)
        return min(used, line * CGFloat(maxLines)).rounded(.up)
    }

    /// Gives the container the width the field draws in, never a width SwiftUI only measured.
    @MainActor static func fitContainer(of view: NSTextView) {
        guard let container = view.textContainer, let layout = view.layoutManager else { return }
        let width = view.bounds.width - 2 * view.textContainerInset.width
        guard width > 0, container.containerSize.width != width else { return }
        container.containerSize = NSSize(width: width, height: .greatestFiniteMagnitude)
        layout.ensureLayout(for: container)
    }

    private func style(_ view: NSTextView) {
        let font = theme.nsFont(.body)
        let ink = NSColor(theme.palette.ink)
        if view.font != font { view.font = font }
        view.textColor = ink
        view.insertionPointColor = NSColor(theme.terminal ? theme.palette.action : theme.palette.tint)
        view.typingAttributes = [.font: font, .foregroundColor: ink]
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var field: MacComposerField

        init(_ field: MacComposerField) {
            self.field = field
        }

        func textDidChange(_ notification: Notification) {
            guard let view = notification.object as? NSTextView else { return }
            field.text = view.string
            view.scrollRangeToVisible(view.selectedRange())
        }

        /// Return sends; with Shift or Option it starts a new line. An input method that composes
        /// takes Return itself before it reaches here.
        func textView(_ view: NSTextView, doCommandBy selector: Selector) -> Bool {
            guard selector == #selector(NSResponder.insertNewline(_:)) else { return false }
            let flags = NSApp.currentEvent?.modifierFlags ?? []
            if flags.contains(.shift) || flags.contains(.option) || view.hasMarkedText() {
                view.insertNewlineIgnoringFieldEditor(nil)
                return true
            }
            field.send()
            return true
        }
    }
}
#endif
