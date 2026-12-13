#if os(macOS)
import AppKit
import SwiftUI

/// Under UI tests, the window opens on the main display: a Mac with several displays can restore
/// it on another one, where the tests cannot click it. Outside tests it does nothing.
struct TestWindowPlacement: NSViewRepresentable {
    static var active: Bool { ProcessInfo.processInfo.environment["BUCCANET_TEST_KEYCHAIN"] == "1" }

    func makeNSView(context: Context) -> NSView { PlacingView() }
    func updateNSView(_ view: NSView, context: Context) {}

    private final class PlacingView: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard TestWindowPlacement.active, let window, let screen = NSScreen.screens.first else { return }
            let visible = screen.visibleFrame
            let size = NSSize(width: min(window.frame.width, visible.width), height: min(window.frame.height, visible.height))
            window.setFrame(NSRect(origin: NSPoint(x: visible.minX, y: visible.maxY - size.height), size: size), display: true)
        }
    }
}
#endif
