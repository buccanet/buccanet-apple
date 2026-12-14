import SwiftUI

/// The room at a glance. Everyday: a small stack of member faces in the navigation bar, the room's
/// name centred under it with a line under the name. Terminal: the name and that line in the bar,
/// without faces. The line names the members, or says who types or works, or that the relay is out
/// of reach.
struct ConversationHeader: ToolbarContent {
    let room: RoomInfo
    let title: String
    let subtitle: String
    let theme: Theme
    let showPeople: () -> Void
    let invite: () -> Void
    /// Opens Add people; nil in a direct chat, which stays between two persons and takes no
    /// invite link either.
    let addPeople: (() -> Void)?
    let showAppearance: () -> Void
    /// Opens this room's wallpaper and bubble colour.
    let showWallpaper: () -> Void
    let search: () -> Void
    /// Asks before leaving the room; here as well as at the foot of the details, so it is one
    /// menu away and reachable from the keyboard.
    let leave: () -> Void

    var body: some ToolbarContent {
        #if os(macOS)
        // The Mac bar would set the header in a glass capsule too narrow for the Terminal title.
        if #available(macOS 26, *) { header.sharedBackgroundVisibility(.hidden) } else { header }
        #else
        header
        #endif
        actions
    }

    private var header: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            if theme.terminal {
                VStack(spacing: 0) {
                    Text(title).font(theme.level(.heading)).foregroundStyle(theme.palette.ink).accessibilityAddTraits(.isHeader)
                    Text(subtitle).font(theme.level(.small)).foregroundStyle(theme.palette.muted).accessibilityIdentifier("conversation-subtitle")
                }
                .lineLimit(1)
                #if os(macOS)
                .fixedSize()
                #endif
            } else {
                Button(action: showPeople) { FaceStack(faces: ConversationModel.faces(room), size: Size.avatarBar) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(String(localized: "Members of \(title)"))
            }
        }
    }

    @ToolbarContentBuilder
    private var actions: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button(action: showPeople) {
                if theme.terminal {
                    Label { Text(verbatim: "\(ConversationModel.faces(room).count)") } icon: { Image(systemName: "person.2") }
                        .labelStyle(.titleAndIcon)
                } else {
                    Label("People", systemImage: "info.circle")
                }
            }
            .accessibilityLabel("People")
            .accessibilityIdentifier("people")
        }
        ToolbarItem(placement: .primaryAction) {
            Menu {
                if let addPeople {
                    Button("Add people", systemImage: "person.2.badge.plus", action: addPeople)
                        .accessibilityIdentifier("add-people")
                }
                if addPeople != nil {
                    Button("Invite with a link", systemImage: "link.badge.plus", action: invite)
                        .accessibilityIdentifier("invite-link")
                }
                Button("Search", systemImage: "magnifyingglass", action: search)
                    .accessibilityIdentifier("room-search")
                Button("Appearance", systemImage: "paintpalette", action: showAppearance)
                Button("Wallpaper and colour", systemImage: "photo.artframe", action: showWallpaper)
                    .accessibilityIdentifier("room-wallpaper")
                Divider()
                Button(ChatWording.leave(room), systemImage: room.peer == nil ? "rectangle.portrait.and.arrow.right" : "trash", role: .destructive, action: leave)
                    .accessibilityIdentifier("leave-room-menu")
            } label: {
                // The Mac's toolbar keeps the label's identifier and drops the menu's.
                Label("More", systemImage: "ellipsis.circle").accessibilityIdentifier("conversation-more")
            }
            .accessibilityIdentifier("conversation-more")
        }
    }
}

/// Under the Everyday bar: the room's name and the line under it. The line keeps its height
/// whatever it says, so the conversation never moves when someone starts typing.
struct ConversationTitle: View {
    @Environment(\.theme) private var theme
    let title: String
    let subtitle: String
    /// Set while new messages disappear: a timer shows beside the name.
    var disappearing: UInt32 = 0

    var body: some View {
        VStack(spacing: Space.xs / 2) {
            HStack(spacing: Space.xs) {
                Text(title)
                    .font(theme.level(.title))
                    .foregroundStyle(theme.palette.ink)
                    .accessibilityAddTraits(.isHeader)
                if disappearing > 0 {
                    Image(systemName: "timer")
                        .font(theme.level(.secondary))
                        .foregroundStyle(theme.palette.muted)
                        .accessibilityLabel(String(localized: "Messages disappear after \(DisappearingTime.label(disappearing))"))
                        .accessibilityIdentifier("disappearing-timer")
                }
            }
            Text(subtitle)
                .font(theme.level(.secondary))
                .foregroundStyle(theme.palette.muted)
                .contentTransition(.opacity)
                .animation(Motion.micro, value: subtitle)
                .accessibilityIdentifier("conversation-subtitle")
        }
        .lineLimit(1)
        .multilineTextAlignment(.center)
        .padding(.horizontal, Space.lg)
        .padding(.bottom, Space.sm)
        .frame(maxWidth: .infinity)
        // At the accessibility sizes the bar text stops growing, so the messages keep the screen;
        // the messages themselves grow on.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}
