import Foundation
import Observation

/// What the person chose while making a group, kept across the steps so Back loses nothing: the
/// people first, then the name, photo and description, then the settings.
@MainActor
@Observable
final class GroupForm {
    var picked: [String] = []
    var title = ""
    var about = ""
    /// The photo as the core takes it: a square JPEG under 64 KB.
    var photo = Data()
    var approval = true
    var maxMembers = 32
    var adminsOnly = false
    var disappearingSecs: UInt32 = 0
    var shareHistory = true

    func toggle(_ personId: String) {
        if let index = picked.firstIndex(of: personId) {
            picked.remove(at: index)
        } else {
            picked.append(personId)
        }
    }

    /// The group the core creates in one call, checked before the room exists.
    var draft: GroupDraft {
        var policy = defaultRoomPolicy()
        policy.approval = approval
        policy.maxMembers = UInt32(maxMembers)
        let description = about.trimmingCharacters(in: .whitespacesAndNewlines)
        return GroupDraft(
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            description: description.isEmpty ? nil : description,
            photo: photo,
            policy: policy,
            settings: SettingsEdit(adminsOnly: adminsOnly, disappearingSecs: disappearingSecs, shareHistory: shareHistory),
            persons: picked
        )
    }
}
