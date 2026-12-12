import SwiftUI
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// The spacing scale, on a 4 point grid. Related items sit closer than independent groups:
/// messages of one run are `xs` apart, a new sender starts `lg` below. DESIGN.md lists the same values.
enum Space {
    static let xs: CGFloat = 4
    static let sm: CGFloat = 8
    static let md: CGFloat = 12
    static let lg: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
}

/// The corner radii. Each tells what an element is: Terminal squares, a bubble's tail, bubbles,
/// floating notices and cards. Avatars, round buttons and pills use `Circle` or `Capsule`.
enum Radius {
    static let terminal: CGFloat = 4
    static let tail: CGFloat = 6
    static let card: CGFloat = 16
    static let bubble: CGFloat = 18
}

/// Sizes tied to touch and to faces: the smallest target a finger or pointer hits, and the avatars.
enum Size {
    static let touch: CGFloat = 44
    static let avatarRow: CGFloat = 52
    static let avatarMessage: CGFloat = 36
    static let avatarBar: CGFloat = 30
}

/// Durations of the interface's motion: a state change of one control, a change inside the
/// screen, and a move from one screen to another.
/// With Reduce Motion on, nothing slides or scales: each change shows at once.
enum Motion {
    static var micro: Animation? { reduced ? nil : .easeOut(duration: 0.15) }
    static var context: Animation? { reduced ? nil : .easeInOut(duration: 0.22) }
    static var screen: Animation? { reduced ? nil : .easeInOut(duration: 0.28) }

    static var reduced: Bool {
        #if os(iOS)
        UIAccessibility.isReduceMotionEnabled
        #else
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        #endif
    }
}

/// The two levels of things that float over the conversation in Everyday: a pinned card and a
/// passing notice. Terminal draws a 1 point outline in their place.
enum Elevation {
    case pinned
    case floating

    var opacity: Double { self == .pinned ? 0.1 : 0.18 }
    var radius: CGFloat { self == .pinned ? 10 : 12 }
    var lift: CGFloat { self == .pinned ? 3 : 4 }
}

extension View {
    /// The shadow of an elevation; none in Terminal.
    func elevation(_ level: Elevation, terminal: Bool) -> some View {
        shadow(color: .black.opacity(terminal ? 0 : level.opacity), radius: level.radius, y: level.lift)
    }
}
