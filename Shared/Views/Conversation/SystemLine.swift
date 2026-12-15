import SwiftUI

/// What happened to the room, at its place among the messages: a centred quiet line with no bubble,
/// no author and no actions.
struct SystemLine: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    @Environment(\.roomLook) private var look
    let event: SystemEvent

    var body: some View {
        let sentence = Self.sentence(event, me: session.me?.deviceId)
        Text(theme.terminal ? "* " + sentence.lowercased() : sentence)
            .font(theme.level(.meta))
            .foregroundStyle(theme.palette.muted)
            .multilineTextAlignment(.center)
            .padding(.horizontal, Space.md)
            .padding(.vertical, Space.xs)
            .background(plate, in: Capsule())
            .frame(maxWidth: .infinity)
            .padding(.top, Space.md)
            .accessibilityIdentifier("system-line")
    }

    /// A wallpaper needs a plate opaque enough for the quiet ink to read on it.
    private var plate: Color {
        if theme.terminal { return .clear }
        return look.wallpaperSwatch == nil ? theme.palette.quietFill.opacity(0.6) : theme.palette.ground.opacity(0.92)
    }

    /// The sentence a room event reads as, in the person's language; this device's own joining
    /// reads "You joined".
    static func sentence(_ event: SystemEvent, me: String? = nil) -> String {
        switch event {
        case let .memberJoined(deviceId, _) where deviceId == me: String(localized: "You joined")
        case let .memberJoined(_, name): String(localized: "\(name) joined")
        case let .memberLeft(_, name): String(localized: "\(name) left")
        case let .adminAdded(_, name): String(localized: "\(name) is now an admin")
        case let .adminRemoved(_, name): String(localized: "\(name) is no longer an admin")
        case let .titleChanged(title): String(localized: "The room is now called \(title)")
        case .descriptionChanged: String(localized: "The description changed")
        case .photoChanged: String(localized: "The room photo changed")
        case let .adminsOnly(on): on ? String(localized: "Only admins can send messages now") : String(localized: "Everyone can send messages now")
        case let .disappearing(secs): disappearing(secs)
        case let .historySharing(on): on
            ? String(localized: "New members now receive earlier messages")
            : String(localized: "New members no longer receive earlier messages")
        case let .approval(on): on
            ? String(localized: "An admin now lets each new member in")
            : String(localized: "New members now join without waiting for an admin")
        case let .memberLimit(max): String(localized: "The room now takes up to \(Int(max)) members")
        case let .agentBurst(burst): agentBurst(burst)
        }
    }

    /// The largest u32 stands for agents writing in a row without a limit.
    private static func agentBurst(_ burst: UInt32) -> String {
        guard burst != UInt32.max else { return String(localized: "Agents can now send messages in a row without a limit") }
        return String(localized: "Agents can now send \(Int(burst)) messages in a row before a person writes")
    }

    private static func disappearing(_ secs: UInt32) -> String {
        guard secs > 0 else { return String(localized: "Messages no longer disappear") }
        return String(localized: "New messages disappear after \(DisappearingTime.label(secs))")
    }
}

/// The disappearing times an admin can choose, and how each reads.
enum DisappearingTime {
    static let choices: [UInt32] = [0, 86_400, 604_800, 7_776_000]

    static func label(_ secs: UInt32) -> String {
        switch secs {
        case 0: String(localized: "Off")
        case 86_400: String(localized: "24 hours")
        case 604_800: String(localized: "7 days")
        case 7_776_000: String(localized: "90 days")
        default: Duration.seconds(Int(secs)).formatted(.units(allowed: [.days, .hours, .minutes], width: .wide))
        }
    }
}
