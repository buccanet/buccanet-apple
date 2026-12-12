import SwiftUI

/// A fill and the ink drawn on it: a person's avatar and its initials, an agent's square and its
/// mark, the tile of a QR code and its modules.
struct AvatarTint {
    let fill: Color
    let ink: Color
}

/// Every colour of one preset. The Android app holds the same values in its Palette.kt, so both
/// apps look alike. This file is the only place a colour value is written.
struct Palette {
    /// The conversation's ground, and the lists' ground and rows; nil keeps the system's grouped colours.
    let ground: Color
    let listGround: Color?
    let row: Color?
    let ink: Color
    let muted: Color
    let separator: Color
    let outline: Color
    let error: Color
    /// Text buttons, links and switches: a darker green on light grounds, where the fresh green reads poorly.
    let tint: Color
    /// The fresh green of the main action and of my bubbles, with the dark ink that reads on it.
    let action: Color
    let onAction: Color
    /// The time and ticks inside my bubble.
    let ownMeta: Color
    /// The two ticks of a message every other member read, in the accent blue that reads on my bubble.
    let readTick: Color
    let theirBubble: Color
    /// Quiet controls: Not now, the invite button and the composer's field.
    let quietFill: Color
    let agentBubble: Color
    /// Agent text: names, the AI label and the working line.
    let agentInk: Color
    let agentBadge: Color
    let onAgentBadge: Color
    let joinCard: Color
    /// A QR code: dark modules on a light tile in every preset, the polarity camera scanners read.
    let code: AvatarTint
    let tints: [AvatarTint]
    /// An agent's face: agentHue0 to agentHue7 in the order of `AgentIdentity.symbols`, the same
    /// order as the Android Palette.kt. The ink is the symbol's colour.
    let agentHues: [AvatarTint]
}

private extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

private enum Green {
    static let fresh = Color(hex: 0x8DC21F)
    static let ink = Color(hex: 0x172100)
    static let meta = Color(hex: 0x2E3D05)
}

extension Palette {
    static let everydayLight = Palette(
        ground: Color(hex: 0xFFFFFF),
        listGround: nil,
        row: nil,
        ink: Color(hex: 0x1D1D1B),
        muted: Color(hex: 0x5C5C58),
        separator: Color(hex: 0xD9D9D5),
        outline: Color(hex: 0x85857F),
        error: Color(hex: 0xB3261E),
        tint: Color(hex: 0x3F6A00),
        action: Green.fresh,
        onAction: Green.ink,
        ownMeta: Green.meta,
        readTick: Color(hex: 0x0B4AB0),
        theirBubble: Color(hex: 0xF0F0EE),
        quietFill: Color(hex: 0xECECEA),
        agentBubble: Color(hex: 0xDCEBFF),
        agentInk: Color(hex: 0x1D5FC9),
        agentBadge: Color(hex: 0x1D5FC9),
        onAgentBadge: Color(hex: 0xFFFFFF),
        joinCard: Color(hex: 0xF1F8E4),
        code: AvatarTint(fill: Color(hex: 0xFFFFFF), ink: Color(hex: 0x1D1D1B)),
        tints: [
            AvatarTint(fill: Color(hex: 0xE4F2C7), ink: Color(hex: 0x3B5A00)),
            AvatarTint(fill: Color(hex: 0xFDE8C8), ink: Color(hex: 0x7A4600)),
            AvatarTint(fill: Color(hex: 0xFADDE0), ink: Color(hex: 0x8C2A36)),
            AvatarTint(fill: Color(hex: 0xE8E1F9), ink: Color(hex: 0x4E3A8E)),
            AvatarTint(fill: Color(hex: 0xD4F1EB), ink: Color(hex: 0x135E52)),
            AvatarTint(fill: Color(hex: 0xEDE5D8), ink: Color(hex: 0x5A4527)),
        ],
        agentHues: [
            AvatarTint(fill: Color(hex: 0xEDE4FF), ink: Color(hex: 0x7246E8)),
            AvatarTint(fill: Color(hex: 0xFFF0C2), ink: Color(hex: 0x9A6A00)),
            AvatarTint(fill: Color(hex: 0xD5F3EC), ink: Color(hex: 0x0B7F69)),
            AvatarTint(fill: Color(hex: 0xFFE3D3), ink: Color(hex: 0xD24E14)),
            AvatarTint(fill: Color(hex: 0xDCEBFF), ink: Color(hex: 0x2F7CF6)),
            AvatarTint(fill: Color(hex: 0xFDE0EF), ink: Color(hex: 0xC02A72)),
            AvatarTint(fill: Color(hex: 0xD6F1FB), ink: Color(hex: 0x087DA3)),
            AvatarTint(fill: Color(hex: 0xE2E5FF), ink: Color(hex: 0x4655CC)),
        ]
    )

    static let everydayDark = Palette(
        ground: Color(hex: 0x1A1716),
        listGround: Color(hex: 0x141211),
        row: Color(hex: 0x252120),
        ink: Color(hex: 0xF3EFEE),
        muted: Color(hex: 0xBBB3B0),
        separator: Color(hex: 0x45403D),
        outline: Color(hex: 0x8E8582),
        error: Color(hex: 0xFFB4AB),
        tint: Green.fresh,
        action: Green.fresh,
        onAction: Green.ink,
        ownMeta: Green.meta,
        readTick: Color(hex: 0x0B4AB0),
        theirBubble: Color(hex: 0x332D2B),
        quietFill: Color(hex: 0x38332F),
        agentBubble: Color(hex: 0x22324A),
        agentInk: Color(hex: 0xA8C8FF),
        agentBadge: Color(hex: 0x8DB8FF),
        onAgentBadge: Color(hex: 0x0B1E3D),
        joinCard: Color(hex: 0x2A2523),
        code: AvatarTint(fill: Color(hex: 0xF3EFEE), ink: Color(hex: 0x1A1716)),
        tints: [
            AvatarTint(fill: Color(hex: 0x33421A), ink: Color(hex: 0xC8E68F)),
            AvatarTint(fill: Color(hex: 0x4A3518), ink: Color(hex: 0xF5C98A)),
            AvatarTint(fill: Color(hex: 0x4B2429), ink: Color(hex: 0xF4B4BC)),
            AvatarTint(fill: Color(hex: 0x352C52), ink: Color(hex: 0xCFC2F7)),
            AvatarTint(fill: Color(hex: 0x173F39), ink: Color(hex: 0x96E0D2)),
            AvatarTint(fill: Color(hex: 0x3D3428), ink: Color(hex: 0xE1CFB2)),
        ],
        agentHues: [
            AvatarTint(fill: Color(hex: 0x2F2647), ink: Color(hex: 0xC4AEFF)),
            AvatarTint(fill: Color(hex: 0x3A3016), ink: Color(hex: 0xF2C14E)),
            AvatarTint(fill: Color(hex: 0x173A33), ink: Color(hex: 0x6FD8BF)),
            AvatarTint(fill: Color(hex: 0x42271A), ink: Color(hex: 0xFF9E6E)),
            AvatarTint(fill: Color(hex: 0x22324A), ink: Color(hex: 0x8DB8FF)),
            AvatarTint(fill: Color(hex: 0x41213A), ink: Color(hex: 0xF59CC8)),
            AvatarTint(fill: Color(hex: 0x163742), ink: Color(hex: 0x74D3F2)),
            AvatarTint(fill: Color(hex: 0x262B4D), ink: Color(hex: 0xA9B3FF)),
        ]
    )

    /// Near black, phosphor green for me and the actions, cyan for agents, light grey for everyone else.
    static let terminal = Palette(
        ground: Color(hex: 0x0A0C0A),
        listGround: Color(hex: 0x070807),
        row: Color(hex: 0x131713),
        ink: Color(hex: 0xE2E7DA),
        muted: Color(hex: 0x8F988B),
        separator: Color(hex: 0x262C25),
        outline: Color(hex: 0x59644F),
        error: Color(hex: 0xFF7A6B),
        tint: Color(hex: 0x9BD20F),
        action: Color(hex: 0x9BD20F),
        onAction: Color(hex: 0x0A0C0A),
        ownMeta: Color(hex: 0x8F988B),
        readTick: Color(hex: 0x6FA8FF),
        theirBubble: Color(hex: 0x0A0C0A),
        quietFill: Color(hex: 0x131713),
        agentBubble: Color(hex: 0x0E2226),
        agentInk: Color(hex: 0x5ED3E6),
        agentBadge: Color(hex: 0x5ED3E6),
        onAgentBadge: Color(hex: 0x001F24),
        joinCard: Color(hex: 0x10170A),
        code: AvatarTint(fill: Color(hex: 0xE2E7DA), ink: Color(hex: 0x0A0C0A)),
        tints: [AvatarTint(fill: Color(hex: 0x131713), ink: Color(hex: 0xE2E7DA))],
        agentHues: [
            AvatarTint(fill: Color(hex: 0x1A1426), ink: Color(hex: 0xB79CFF)),
            AvatarTint(fill: Color(hex: 0x221C0A), ink: Color(hex: 0xF5C542)),
            AvatarTint(fill: Color(hex: 0x0B211C), ink: Color(hex: 0x4FD6B4)),
            AvatarTint(fill: Color(hex: 0x26140B), ink: Color(hex: 0xFF8A4C)),
            AvatarTint(fill: Color(hex: 0x0E1A2A), ink: Color(hex: 0x6FA8FF)),
            AvatarTint(fill: Color(hex: 0x24101C), ink: Color(hex: 0xFF7DBA)),
            AvatarTint(fill: Color(hex: 0x0E2226), ink: Color(hex: 0x5ED3E6)),
            AvatarTint(fill: Color(hex: 0x14172A), ink: Color(hex: 0x9AA5FF)),
        ]
    )
}

/// The colours a person picks, the same in every preset: the pens that draw on a photo before it
/// leaves, and a room's wallpaper and bubble colour.
enum Swatches {
    static let pens: [Color] = [
        Color(hex: 0xFFFFFF), Color(hex: 0x000000), Color(hex: 0xEE4236),
        Color(hex: 0xFCCC2E), Color(hex: 0x4DBF4D), Color(hex: 0x2E80F5),
    ]

    /// A wallpaper fades from its first colour at the top to its second at the bottom.
    struct Wallpaper {
        let id: String
        let name: LocalizedStringResource
        let top: Color
        let bottom: Color
    }

    static let wallpapers: [Wallpaper] = [
        Wallpaper(id: "sage", name: "Sage", top: Color(hex: 0xDDE8D0), bottom: Color(hex: 0xC9DBB6)),
        Wallpaper(id: "sand", name: "Sand", top: Color(hex: 0xF3E6CF), bottom: Color(hex: 0xE6D3B1)),
        Wallpaper(id: "sky", name: "Sky", top: Color(hex: 0xD6E6F5), bottom: Color(hex: 0xBFD5EC)),
        Wallpaper(id: "blush", name: "Blush", top: Color(hex: 0xF6DCDD), bottom: Color(hex: 0xECC4C7)),
        Wallpaper(id: "night", name: "Night", top: Color(hex: 0x1F2A33), bottom: Color(hex: 0x111820)),
        Wallpaper(id: "forest", name: "Forest", top: Color(hex: 0x1E2B1E), bottom: Color(hex: 0x121A12)),
        Wallpaper(id: "plum", name: "Plum", top: Color(hex: 0x2B1F33), bottom: Color(hex: 0x1A1220)),
    ]

    /// Colours for the person's own bubbles, each with an ink that reads on it and the colour of
    /// the read ticks, which must stand apart from the ink of the other ticks.
    struct Bubble {
        let id: String
        let name: LocalizedStringResource
        let fill: Color
        let ink: Color
        let read: Color
    }

    static let bubbles: [Bubble] = [
        Bubble(id: "coral", name: "Coral", fill: Color(hex: 0xFF8A65), ink: Color(hex: 0x2A0E04), read: Color(hex: 0x0B3A8C)),
        Bubble(id: "amber", name: "Amber", fill: Color(hex: 0xFCCC2E), ink: Color(hex: 0x2B2000), read: Color(hex: 0x0B4AB0)),
        Bubble(id: "violet", name: "Violet", fill: Color(hex: 0x7246E8), ink: Color(hex: 0xFFFFFF), read: Color(hex: 0x9FF0FF)),
        Bubble(id: "teal", name: "Teal", fill: Color(hex: 0x0B7F69), ink: Color(hex: 0xFFFFFF), read: Color(hex: 0xA8E6FF)),
        Bubble(id: "graphite", name: "Graphite", fill: Color(hex: 0x3A3A38), ink: Color(hex: 0xFFFFFF), read: Color(hex: 0x6FA8FF)),
    ]
}

extension Palette {
    /// The colour of an author's name in a group, from its id: the same on every device and
    /// launch, and one of the tints made to read on this preset's ground.
    func authorInk(_ id: String) -> Color {
        let hash = id.unicodeScalars.reduce(UInt32(2_166_136_261)) { ($0 ^ $1.value) &* 16_777_619 }
        return tints[Int(hash % UInt32(tints.count))].ink
    }
}
