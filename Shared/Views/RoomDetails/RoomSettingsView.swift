import SwiftUI

/// A room's settings, one tap from its details: who can send messages, how long new messages
/// last, whether new members receive earlier messages, whether joining waits for an admin, and,
/// for an admin, the invite links. A member who is no admin reads them.
struct RoomSettingsView: View {
    @Environment(\.theme) private var theme
    let room: RoomInfo

    var body: some View {
        GroupedList {
            RoomSettingsSection(room: room)
            Section {
                LabeledContent("Approve new members") {
                    Text(room.policy.approval ? String(localized: "Required") : String(localized: "Not required"))
                        .foregroundStyle(theme.palette.muted)
                }
                .accessibilityIdentifier("setting-approval")
            } footer: {
                SectionFooter(room.policy.approval
                    ? "Someone with an invite link waits until an admin lets them in. This is set when the room is made."
                    : "Anyone with an invite link comes in at once. This is set when the room is made.")
            }
            .themedRows()
            if room.admin { InviteLinksSection(room: room) }
        }
        .themedList()
        .themedTitle("Room settings")
    }
}
