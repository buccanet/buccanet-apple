import Foundation

/// What the session tells the person through system notifications.
extension Session {
    /// Shows a room from a notification; a device waiting in the devices room opens Devices.
    func show(roomId: String) {
        if rooms.contains(where: { $0.roomId == roomId }) {
            selectedRoom = roomId
        } else if waitingDevices.contains(where: { $0.roomId == roomId }) {
            request = .devices
        }
    }

    /// Every join request is announced. A message is when the core says it notifies, by its author
    /// and the room's choices, and its room is not the one on screen.
    func alert(for event: ClientEvent) async {
        guard let alerts else { return }
        switch event {
        case let .joinRequested(request):
            alerts.post(title: joinTitle(request), body: joinBody(request), roomId: request.roomId, id: request.requestId)
        case let .message(message) where !onScreen(message.roomId):
            guard await client?.notifies(message: message) == true else { return }
            alerts.post(title: roomTitle(message.roomId, author: message.authorName), body: MediaWording.line(message), roomId: message.roomId, id: "\(message.roomId)/\(message.seq)")
        case let .reactionReceived(roomId, messageId, emoji, name, excerpt) where !onScreen(roomId):
            let title = String(localized: "\(name) reacted \(emoji)")
            alerts.post(title: title, body: excerpt, roomId: roomId, id: "\(roomId)/reaction/\(messageId)")
        default:
            break
        }
    }

    /// The room the person sees has nothing left to announce: its message alerts go.
    func clearSeenRoom() {
        guard active, let room = selectedRoom else { return }
        alerts?.clear(roomId: room)
    }

    private func onScreen(_ roomId: String) -> Bool {
        active && selectedRoom == roomId
    }

    private func joinTitle(_ request: PendingJoin) -> String {
        request.code == nil ? String(localized: "\(request.name) asks to join") : String(localized: "A device asks to join your devices")
    }

    private func joinBody(_ request: PendingJoin) -> String {
        if let code = request.code { return String(localized: "\(request.name) shows the code \(code). Open Devices to let it in.") }
        let room = rooms.first { $0.roomId == request.roomId }.flatMap(displayName) ?? String(localized: "your room")
        return String(localized: "Open \(room) to let them in or decline.")
    }

    /// A direct chat is titled by the author alone; a room by its name and the author.
    private func roomTitle(_ roomId: String, author: String) -> String {
        guard let room = rooms.first(where: { $0.roomId == roomId }), room.peer == nil, let name = displayName(room) else { return author }
        return String(localized: "\(author) in \(name)")
    }
}
