import SwiftUI

/// The room at a glance. Everyday: a small stack of member faces in the navigation bar, the room's
/// name centred under it with a line of member names. Terminal: the name and the handles in the
/// bar, without faces.
struct ConversationHeader: ToolbarContent {
    let room: RoomInfo
    let title: String
    let names: String
    let theme: Theme
    let showPeople: () -> Void
    let invite: () -> Void
    /// Opens Add people; nil in a direct chat, which stays between two persons.
    let addPeople: (() -> Void)?
    let showAppearance: () -> Void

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
                VStack(spacing: 1) {
                    Text(title).font(theme.font(.headline)).foregroundStyle(theme.palette.ink).accessibilityAddTraits(.isHeader)
                    Text(names).font(theme.font(.caption)).foregroundStyle(theme.palette.muted)
                }
                .lineLimit(1)
                #if os(macOS)
                .fixedSize()
                #endif
            } else {
                Button(action: showPeople) { FaceStack(faces: ConversationModel.faces(room), size: 30) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Members of \(title)")
            }
        }
    }

    @ToolbarContentBuilder
    private var actions: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button(action: showPeople) {
                if theme.terminal {
                    Label("\(ConversationModel.faces(room).count)", systemImage: "person.2").labelStyle(.titleAndIcon)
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
                Button("Invite with a link", systemImage: "link.badge.plus", action: invite)
                    .accessibilityIdentifier("invite-link")
                Button("Appearance", systemImage: "paintpalette", action: showAppearance)
            } label: {
                Label("More", systemImage: "ellipsis.circle")
            }
            .accessibilityIdentifier("conversation-more")
        }
    }
}

/// Under the Everyday bar: the room's name and who is in it.
struct ConversationTitle: View {
    @Environment(\.theme) private var theme
    let title: String
    let names: String

    var body: some View {
        VStack(spacing: 2) {
            Text(title)
                .font(theme.font(.title3, .bold))
                .foregroundStyle(theme.palette.ink)
                .accessibilityAddTraits(.isHeader)
            Text(names)
                .font(theme.font(.subheadline))
                .foregroundStyle(theme.palette.muted)
        }
        .lineLimit(1)
        .multilineTextAlignment(.center)
        .padding(.horizontal, 20)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
    }
}
