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

    /// Every join request is announced, and a message from someone else is too unless its room
    /// is the one on screen.
    func alert(for event: ClientEvent) {
        guard let alerts else { return }
        switch event {
        case let .joinRequested(request):
            alerts.post(title: joinTitle(request), body: joinBody(request), roomId: request.roomId, id: request.requestId)
        case let .message(message) where !message.own && !onScreen(message.roomId):
            alerts.post(title: roomTitle(message.roomId, author: message.authorName), body: message.text, roomId: message.roomId, id: "\(message.roomId)/\(message.seq)")
        default:
            break
        }
    }

    private func onScreen(_ roomId: String) -> Bool {
        active && selectedRoom == roomId
    }

    private func joinTitle(_ request: PendingJoin) -> String {
        request.code == nil ? "\(request.name) asks to join" : "A device asks to join your devices"
    }

    private func joinBody(_ request: PendingJoin) -> String {
        if let code = request.code { return "\(request.name) shows the code \(code). Open Devices to let it in." }
        let room = rooms.first { $0.roomId == request.roomId }.flatMap(displayName) ?? "your room"
        return "Open \(room) to let them in or decline."
    }

    /// A direct chat is titled by the author alone; a room by its name and the author.
    private func roomTitle(_ roomId: String, author: String) -> String {
        guard let room = rooms.first(where: { $0.roomId == roomId }), room.peer == nil, let name = displayName(room) else { return author }
        return "\(author) in \(name)"
    }
}
