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
    let showAppearance: () -> Void

    var body: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            if theme.terminal {
                VStack(spacing: 1) {
                    Text(title).font(theme.font(.headline)).foregroundStyle(theme.palette.ink).accessibilityAddTraits(.isHeader)
                    Text(names).font(theme.font(.caption)).foregroundStyle(theme.palette.muted)
                }
                .lineLimit(1)
            } else {
                Button(action: showPeople) { FaceStack(faces: ConversationModel.faces(room), size: 30) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Members of \(title)")
            }
        }
        ToolbarItem(placement: .primaryAction) {
            Button(action: showPeople) {
                if theme.terminal {
                    Label("\(ConversationModel.faces(room).count)", systemImage: "person.2").labelStyle(.titleAndIcon)
                } else {
                    Label("People", systemImage: "info.circle")
                }
            }
            .accessibilityLabel("People")
        }
        ToolbarItem(placement: .primaryAction) {
            Menu {
                Button("Invite people", systemImage: "person.badge.plus", action: invite)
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
