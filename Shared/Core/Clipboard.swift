import Foundation
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// The system clipboard on both platforms.
enum Clipboard {
    static func copy(_ text: String) {
        #if os(iOS)
        UIPasteboard.general.string = text
        #else
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #endif
    }

    /// What the Mac clipboard holds: a link copied a moment ago is the one the person wants.
    /// iOS offers a paste button instead of reading it unasked.
    static func copiedText() -> String? {
        #if os(macOS)
        return NSPasteboard.general.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines)
        #else
        return nil
        #endif
    }
}
