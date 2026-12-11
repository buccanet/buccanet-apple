import Observation
import SwiftUI

/// A room's wallpaper and bubble colour, kept on this device alone: each room has its own, and
/// changing one leaves the others as they are.
struct RoomLook: Equatable {
    var wallpaper: String?
    var bubble: String?

    static let plain = RoomLook()

    var wallpaperSwatch: Swatches.Wallpaper? { wallpaper.flatMap { id in Swatches.wallpapers.first { $0.id == id } } }
    var bubbleSwatch: Swatches.Bubble? { bubble.flatMap { id in Swatches.bubbles.first { $0.id == id } } }

    /// The person's own bubble in this room: its fill, its text, its time, and its read ticks.
    func ownFill(_ palette: Palette) -> Color { bubbleSwatch?.fill ?? palette.action }
    func ownInk(_ palette: Palette) -> Color { bubbleSwatch?.ink ?? palette.onAction }
    func ownMeta(_ palette: Palette) -> Color { bubbleSwatch.map { $0.ink.opacity(0.75) } ?? palette.ownMeta }
    func readTick(_ palette: Palette) -> Color { bubbleSwatch?.read ?? palette.readTick }
}

/// The looks of the rooms, read from the device's defaults once and written on every change.
@MainActor
@Observable
final class RoomLooks {
    static let shared = RoomLooks()

    private var looks: [String: RoomLook] = [:]
    private let defaults = UserDefaults.standard
    private static func key(_ roomId: String) -> String { "room.look.\(roomId)" }

    func look(_ roomId: String) -> RoomLook {
        if let known = looks[roomId] { return known }
        let stored = defaults.dictionary(forKey: Self.key(roomId)) as? [String: String] ?? [:]
        let look = RoomLook(wallpaper: stored["wallpaper"], bubble: stored["bubble"])
        looks[roomId] = look
        return look
    }

    func set(_ look: RoomLook, for roomId: String) {
        looks[roomId] = look
        var stored: [String: String] = [:]
        stored["wallpaper"] = look.wallpaper
        stored["bubble"] = look.bubble
        if stored.isEmpty { defaults.removeObject(forKey: Self.key(roomId)) } else { defaults.set(stored, forKey: Self.key(roomId)) }
    }
}

extension EnvironmentValues {
    /// The look of the room on screen, which bubbles, ticks and separators read.
    @Entry var roomLook = RoomLook.plain
}

/// The ground of a conversation: the preset's ground, or the room's wallpaper.
struct RoomBackdrop: View {
    @Environment(\.theme) private var theme
    let look: RoomLook

    var body: some View {
        if let wallpaper = look.wallpaperSwatch, !theme.terminal {
            LinearGradient(colors: [wallpaper.top, wallpaper.bottom], startPoint: .top, endPoint: .bottom)
        } else {
            theme.palette.ground
        }
    }
}

extension View {
    /// A plate under quiet text that sits on a wallpaper, such as a day separator, so it reads on
    /// any wallpaper: light under dark text, dark under light text. Without a wallpaper it adds nothing.
    func wallpaperPlate(_ look: RoomLook, palette: Palette) -> some View {
        background(look.wallpaperSwatch == nil ? Color.clear : palette.ground.opacity(0.92), in: Capsule())
    }
}
