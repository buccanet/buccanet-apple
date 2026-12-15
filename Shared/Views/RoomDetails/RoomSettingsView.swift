import SwiftUI

/// A room's settings, one tap from its details: who can send messages, how long new messages
/// last, whether new members receive earlier messages, whether joining waits for an admin, and,
/// for an admin, the invite links. A member who is no admin reads them.
struct RoomSettingsView: View {
    let room: RoomInfo

    var body: some View {
        GroupedList {
            RoomSettingsSection(room: room)
            if room.admin { InviteLinksSection(room: room) }
        }
        .themedList()
        .themedTitle("Room settings")
    }
}
