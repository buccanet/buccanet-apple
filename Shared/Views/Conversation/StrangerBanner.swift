import SwiftUI

/// At the top of a direct chat with someone who is not a contact: a calm note that says so, with
/// Add and Block, and Report from Block. It signals a risk without claiming one, and goes once the
/// person is added.
struct StrangerBanner: View {
    @Environment(Session.self) private var session
    @Environment(ConversationController.self) private var controller
    @Environment(\.theme) private var theme
    let room: RoomInfo
    @State private var blocking = false

    private var peer: MemberInfo? {
        room.members.first { $0.personId == room.peer && !session.isOwnDevice($0) }
    }

    var body: some View {
        if room.stranger, let peer, let personId = peer.personId {
            HStack(spacing: Space.md) {
                Image(systemName: "person.crop.circle.badge.questionmark").foregroundStyle(theme.palette.muted)
                Text("Not in your contacts").font(theme.level(.secondary)).foregroundStyle(theme.palette.ink)
                Spacer(minLength: Space.sm)
                Button("Add") { add(personId) }.accessibilityIdentifier("stranger-add")
                Button("Block") { blocking = true }.accessibilityIdentifier("stranger-block")
            }
            .font(theme.level(.secondary, .semibold))
            .buttonStyle(.plain)
            .foregroundStyle(theme.palette.tint)
            .padding(.horizontal, Space.lg)
            .padding(.vertical, Space.sm)
            .background(theme.palette.quietFill)
            .confirmationDialog(String(localized: "Block \(peer.name)?"), isPresented: $blocking, titleVisibility: .visible) {
                Button("Block", role: .destructive) { block(personId, name: peer.name) }
                Button("Report and block") { controller.sheet = .report(Reporting.target(peer, in: room)) }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(BlockConfirmationWording.explanation(peer.name))
            }
        }
    }

    private func add(_ personId: String) {
        Task {
            do { try await session.addContact(personId: personId) } catch { session.notice = ErrorWording.message(for: error) }
            await session.refreshRooms()
        }
    }

    private func block(_ personId: String, name: String) {
        Task {
            do { try await session.block(personId, name: name) } catch { session.notice = ErrorWording.message(for: error) }
            await session.refreshRooms()
        }
    }
}
