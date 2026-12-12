import SwiftUI

/// The kinds of things a room shared, as the core files them: the tabs of a room's shared
/// content and the scopes of the search.
enum SharedTab: CaseIterable {
    case media, files, voice, links, polls

    var core: SharedKind {
        switch self {
        case .media: .media
        case .files: .files
        case .voice: .voice
        case .links: .links
        case .polls: .polls
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .media: "Media"
        case .files: "Files"
        case .voice: "Voice"
        case .links: "Links"
        case .polls: "Polls"
        }
    }

    /// What the search says when nothing of the kind matches on this device.
    var nothing: LocalizedStringResource {
        switch self {
        case .media: "No photos or videos match on this device."
        case .files: "No files match on this device."
        case .voice: "No voice messages match on this device."
        case .links: "No links match on this device."
        case .polls: "No polls match on this device."
        }
    }

    var empty: LocalizedStringResource {
        switch self {
        case .media: "No photos or videos in this room on this device."
        case .files: "No files in this room on this device."
        case .voice: "No voice messages in this room on this device."
        case .links: "No links in this room on this device."
        case .polls: "No polls in this room on this device."
        }
    }
}
