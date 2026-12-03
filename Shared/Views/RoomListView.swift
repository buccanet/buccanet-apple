import SwiftUI

struct RoomListView: View {
    @Environment(Session.self) private var session
    @State private var creating = false
    @State private var joining = false
    @State private var showContacts = false
    @State private var showDevices = false

    var body: some View {
        @Bindable var session = session
        NavigationSplitView {
            List(selection: $session.selectedRoom) {
                InvitationsSection()
                let joins = session.pending.filter { $0.code == nil }
                if !joins.isEmpty {
                    Section("Waiting to join") {
                        ForEach(joins, id: \.requestId) { request in
                            JoinRequestRow(request: request, roomName: roomName(request.roomId))
                        }
                    }
                }
                if !session.waitingDevices.isEmpty {
                    Button("A device asks to join your devices") { showDevices = true }
                        .accessibilityIdentifier("device-waiting")
                }
                ForEach(session.rooms, id: \.roomId) { room in
                    NavigationLink(value: room.roomId) {
                        RoomRow(room: room, name: session.displayName(room), last: session.messages[room.roomId]?.last)
                    }
                }
            }
            .overlay {
                if session.rooms.isEmpty && session.invitations.isEmpty && session.pending.isEmpty {
                    ContentUnavailableView("No room yet", systemImage: "bubble.left.and.bubble.right", description: Text("Create one, or join with an invite link."))
                }
            }
            .navigationTitle("Buccanet")
            // Wide enough for the room names and the four toolbar actions, which macOS otherwise folds into a menu.
            .navigationSplitViewColumnWidth(min: 340, ideal: 360, max: 440)
            .toolbar {
                ToolbarItem { Button("Contacts", systemImage: "person.crop.circle") { showContacts = true }.accessibilityIdentifier("contacts") }
                ToolbarItem { Button("Devices", systemImage: "laptopcomputer.and.iphone") { showDevices = true }.accessibilityIdentifier("devices") }
                ToolbarItem { Button("Join", systemImage: "link") { joining = true }.accessibilityIdentifier("join") }
                ToolbarItem { Button("New room", systemImage: "square.and.pencil") { creating = true }.accessibilityIdentifier("new-room") }
            }
        } detail: {
            if let selection = session.selectedRoom, let room = session.rooms.first(where: { $0.roomId == selection }) {
                ConversationView(room: room)
            } else {
                ContentUnavailableView("Pick a room", systemImage: "bubble.left.and.text.bubble.right")
            }
        }
        .sheet(isPresented: $creating) {
            NewRoomView { roomId in session.selectedRoom = roomId }
        }
        .sheet(isPresented: $joining) { JoinView() }
        .sheet(isPresented: $showContacts) { ContactsView() }
        .sheet(isPresented: $showDevices) { DevicesView() }
        .onChange(of: session.request) {
            switch session.request {
            case .newRoom: creating = true
            case .join: joining = true
            case .contacts: showContacts = true
            case .devices: showDevices = true
            case nil: break
            }
            session.request = nil
        }
    }

    private func roomName(_ roomId: String) -> String {
        session.rooms.first { $0.roomId == roomId }.flatMap(session.displayName) ?? "your room"
    }
}

private struct RoomRow: View {
    let room: RoomInfo
    let name: String?
    let last: ChatMessage?

    var body: some View {
        HStack(spacing: 12) {
            Avatar(name: name ?? "Room", kind: .human, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(name ?? "Untitled room").font(.headline).lineLimit(1)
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
