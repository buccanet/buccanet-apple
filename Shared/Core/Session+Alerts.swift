import Foundation

/// What the session tells the person through system notifications.
extension Session {
    /// The notification delegate and categories, set up as the app launches.
    func prepareAlerts() {
        if alerts == nil { alerts = Alerts(session: self) }
    }

    /// Shows a room from a notification; a device waiting in the devices room opens Devices.
    func show(roomId: String) {
        if rooms.contains(where: { $0.roomId == roomId }) {
            selectedRoom = roomId
        } else if waitingDevices.contains(where: { $0.roomId == roomId }) {
            request = .devices
        }
    }

    /// Every join request is announced. A message is when the core says it notifies, by its author
    /// and the room's choices, and its room is not the one on screen. A room read on any device
    /// takes its notifications down.
    func alert(for event: ClientEvent) async {
        guard let alerts else { return }
        switch event {
        case let .joinRequested(request):
            alerts.post(title: joinTitle(request), body: joinBody(request), roomId: request.roomId, id: request.requestId)
        case let .message(message) where !onScreen(message.roomId):
            guard await client?.notifies(message: message) == true else { return }
            alerts.postMessage(line(message), title: roomTitle(message.roomId), roomId: message.roomId, locked: locked(message.roomId))
        case let .reactionReceived(roomId, messageId, emoji, name, excerpt) where !onScreen(roomId):
            let locked = locked(roomId)
            let title = locked ? "" : String(localized: "\(name) reacted \(emoji)")
            let body = locked ? String(localized: "New message") : excerpt
            alerts.post(title: title, body: body, roomId: roomId, id: "\(roomId)/reaction/\(messageId)")
        case let .roomUpdated(room) where room.unread == 0 && !room.markedUnread:
            alerts.clear(roomId: room.roomId)
        case let .outgoing(message):
            alerts.outgoing(message)
        default:
            break
        }
    }

    /// Sends what the person typed in a notification through the outbox, as the composer does,
    /// opening the device first when the reply launched the app. A text the core could not queue
    /// stays as the room's draft, and a text the relay refused waits in the room with Retry; a
    /// notification says so either way.
    func replyFromNotification(_ text: String, roomId: String) async {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        if client == nil { await boot() }
        guard let client, let alerts else { return }
        do {
            let message = try await client.queueText(roomId: roomId, text: text)
            timelines[roomId]?.show(queued: message)
            await refreshRooms()
            if await alerts.waitForSend(message.id, within: .seconds(25)) == .failed {
                alerts.post(title: roomTitle(roomId), body: String(localized: "Your reply wasn't sent. Open the room to try again."), roomId: roomId, id: "\(roomId)/reply")
            }
        } catch {
            await setDraft(text, replyTo: nil, in: roomId)
            alerts.post(title: roomTitle(roomId), body: String(localized: "Your reply wasn't sent. It waits as a draft in the room."), roomId: roomId, id: "\(roomId)/reply")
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

    private func locked(_ roomId: String) -> Bool {
        rooms.first { $0.roomId == roomId }?.locked ?? false
    }

    /// A line of a room's notification: the author and the text in a group, the text alone in a
    /// direct chat, whose title already names the author.
    private func line(_ message: ChatMessage) -> String {
        let text = MediaWording.line(message)
        let direct = rooms.first { $0.roomId == message.roomId }?.peer != nil
        return direct ? text : "\(message.authorName): \(text)"
    }

    private func joinTitle(_ request: PendingJoin) -> String {
        request.code == nil ? String(localized: "\(request.name) asks to join") : String(localized: "A device asks to join your devices")
    }

    private func joinBody(_ request: PendingJoin) -> String {
        if let code = request.code { return String(localized: "\(request.name) shows the code \(code). Open Devices to let it in.") }
        let room = rooms.first { $0.roomId == request.roomId }.flatMap(displayName) ?? String(localized: "your room")
        return String(localized: "Open \(room) to let them in or decline.")
    }

    /// A room's name, or the other person's in a direct chat.
    private func roomTitle(_ roomId: String) -> String {
        rooms.first { $0.roomId == roomId }.flatMap(displayName) ?? String(localized: "Buccanet")
    }
}
