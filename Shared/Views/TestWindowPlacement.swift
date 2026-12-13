#if os(macOS)
import AppKit

/// Under UI tests, each window that shows moves to the main display: a Mac with several displays
/// can restore it on another one, where the tests cannot click it. It watches the windows from
/// the app delegate, outside the views, and does nothing outside tests.
@MainActor
enum TestWindowPlacement {
    static var active: Bool { ProcessInfo.processInfo.environment["BUCCANET_TEST_KEYCHAIN"] == "1" }

    static func install() {
        guard active else { return }
        NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification, object: nil, queue: .main) { note in
            guard let window = note.object as? NSWindow else { return }
            MainActor.assumeIsolated { place(window) }
        }
    }

    private static func place(_ window: NSWindow) {
        guard let screen = NSScreen.screens.first, window.screen != screen || !screen.visibleFrame.contains(window.frame) else { return }
        let visible = screen.visibleFrame
        let size = NSSize(width: min(window.frame.width, visible.width), height: min(window.frame.height, visible.height))
        window.setFrame(NSRect(origin: NSPoint(x: visible.minX, y: visible.maxY - size.height), size: size), display: true)
    }
}
#endif
