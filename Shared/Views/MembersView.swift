import SwiftUI

struct MembersView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    let room: RoomInfo

    var body: some View {
        NavigationStack {
            List {
                let pending = session.pending.filter { $0.roomId == room.roomId }
                if !pending.isEmpty {
                    Section("Waiting to join") {
                        ForEach(pending, id: \.requestId) { request in
                            HStack {
                                Avatar(name: request.name, kind: request.kind, size: 28)
                                Text(request.name)
                                Spacer()
                                Button("Let in") { Task { try? await session.decide(request, approve: true) } }.buttonStyle(.borderedProminent)
                                Button("Decline") { Task { try? await session.decide(request, approve: false) } }
                            }
                        }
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
                        }
                    }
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
}
