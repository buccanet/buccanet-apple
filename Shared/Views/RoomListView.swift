import SwiftUI

struct RoomListView: View {
    @Environment(Session.self) private var session
    @State private var creating = false
    @State private var joining = false
    @State private var selection: String?

    var body: some View {
        NavigationSplitView {
            List(session.rooms, id: \.roomId, selection: $selection) { room in
                NavigationLink(value: room.roomId) { RoomRow(room: room, last: session.messages[room.roomId]?.last) }
            }
            .overlay {
                if session.rooms.isEmpty {
                    ContentUnavailableView("No room yet", systemImage: "bubble.left.and.bubble.right", description: Text("Create one, or join with an invite link."))
                }
            }
            .navigationTitle("Buccanet")
            .toolbar {
                ToolbarItem { Button("Join", systemImage: "link") { joining = true }.accessibilityIdentifier("join") }
                ToolbarItem { Button("New room", systemImage: "square.and.pencil") { creating = true }.accessibilityIdentifier("new-room") }
            }
        } detail: {
            if let selection, let room = session.rooms.first(where: { $0.roomId == selection }) {
                ConversationView(room: room)
            } else {
                ContentUnavailableView("Pick a room", systemImage: "bubble.left.and.text.bubble.right")
            }
        }
        .sheet(isPresented: $creating) {
            NewRoomView { roomId in selection = roomId }
        }
        .sheet(isPresented: $joining) { JoinView() }
        .onChange(of: session.request) {
            switch session.request {
            case .newRoom: creating = true
            case .join: joining = true
            case nil: break
            }
            session.request = nil
        }
    }
}

private struct RoomRow: View {
    let room: RoomInfo
    let last: ChatMessage?

    var body: some View {
        HStack(spacing: 12) {
            Avatar(name: room.title ?? "Room", kind: .human, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(room.title ?? "Untitled room").font(.headline).lineLimit(1)
                    let agents = room.members.filter { $0.kind == .agent }.count
                    if agents > 0 {
                        Text("\(agents) ai").font(.caption.monospaced()).foregroundStyle(Color.buccanetAgent)
                    }
                }
                Text(last.map { "\($0.own ? "You" : $0.authorName): \($0.text)" } ?? "\(room.members.count) members")
                    .font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
            }
        }
    }
}
