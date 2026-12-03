import SwiftUI

struct MembersView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    let room: RoomInfo
    @State private var error: String?
    /// The member whose action waits for the relay.
    @State private var working: String?

    var body: some View {
        NavigationStack {
            List {
                let pending = session.pending.filter { $0.roomId == room.roomId }
                if !pending.isEmpty {
                    Section("Waiting to join") {
                        ForEach(pending, id: \.requestId) { JoinRequestRow(request: $0) }
                    }
                }
                Section("\(room.members.count) members") {
                    ForEach(room.members, id: \.deviceId) { member in
                        HStack {
                            Avatar(name: member.name, kind: member.kind, size: 28)
                            Text(member.name).font(member.kind == .agent ? .body.monospaced() : .body)
                            if member.deviceId == session.me?.deviceId { Text("(you)").foregroundStyle(.secondary) }
                            Spacer()
                            if member.admin { Text("admin").font(.caption).foregroundStyle(.secondary) }
                            personAction(member)
                        }
                    }
                    if let error { Text(error).font(.caption).foregroundStyle(.red) }
                }
                Section {
                    Text("Messages are end to end encrypted with MLS. The relay keeps sealed messages for 30 days. It holds no member list and no names.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("People")
            .toolbar { ToolbarItem { Button("Done") { dismiss() } } }
        }
    }

    /// Message for a contact, Add contact for anyone else whose person is known; nothing for
    /// this person's own devices.
    @ViewBuilder
    private func personAction(_ member: MemberInfo) -> some View {
        if working == member.deviceId {
            ProgressView().controlSize(.small)
        } else if !session.isOwnDevice(member), let personId = member.personId {
            if session.contact(for: member) != nil {
                Button("Message") { run(member) { try await session.openDirect(personId); dismiss() } }
                    .buttonStyle(.borderless)
                    .accessibilityIdentifier("member-message")
            } else {
                Button("Add contact") { run(member) { try await session.addContact(personId: personId) } }
                    .buttonStyle(.borderless)
                    .accessibilityIdentifier("member-add-contact")
            }
        }
    }

    private func run(_ member: MemberInfo, _ action: @escaping () async throws -> Void) {
        working = member.deviceId
        Task {
            do { try await action(); error = nil } catch { self.error = error.localizedDescription }
            working = nil
        }
    }
}
