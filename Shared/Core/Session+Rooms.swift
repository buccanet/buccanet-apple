import Foundation

/// Polls, events, a room's settings and photo, and checking a member by safety number. Messages
/// show at once in the conversation on screen; the core sends them and reverts a change the relay
/// refuses.
extension Session {
    /// A poll, closing at `closes` when the person set a deadline.
    func queuePoll(_ question: String, options: [String], multiple: Bool, closes: Date?, in roomId: String) async -> Bool {
        await perform { client in
            let closesAtMs = closes.map { UInt64($0.timeIntervalSince1970 * 1000) }
            let message = try await client.queuePollClosing(
                roomId: roomId, question: question, options: options, multiple: multiple, closesAtMs: closesAtMs
            )
            self.timelines[roomId]?.show(queued: message)
        }
    }

    /// The links this device made for a room that still work, newest first.
    func inviteLinks(_ roomId: String) async -> [InviteLinkInfo] {
        (try? await client?.inviteLinks(roomId: roomId)) ?? []
    }

    func revokeInvite(_ inviteId: String, in roomId: String) async {
        await perform { client in try await client.revokeInvite(roomId: roomId, inviteId: inviteId) }
    }

    /// A new question for a poll of the person, within the edit window; the answers stay.
    func editPoll(_ message: ChatMessage, question: String) async -> Bool {
        await perform { client in
            self.timelines[message.roomId]?.update(try await client.editPoll(roomId: message.roomId, messageId: message.id, question: question))
        }
    }

    func vote(_ choices: [UInt32], in message: ChatMessage) async {
        await perform { client in
            self.timelines[message.roomId]?.update(try await client.vote(roomId: message.roomId, messageId: message.id, choices: choices))
        }
    }

    func closePoll(_ message: ChatMessage) async {
        await perform { client in
            self.timelines[message.roomId]?.update(try await client.closePoll(roomId: message.roomId, messageId: message.id))
        }
    }

    func queueEvent(_ event: EventInfo, in roomId: String) async -> Bool {
        await perform { client in
            let message = try await client.queueEvent(roomId: roomId, event: event)
            self.timelines[roomId]?.show(queued: message)
            EventReminders.schedule(message)
        }
    }

    func updateEvent(_ message: ChatMessage, to event: EventInfo) async -> Bool {
        await perform { client in
            let updated = try await client.updateEvent(roomId: message.roomId, messageId: message.id, event: event)
            self.timelines[message.roomId]?.update(updated)
            EventReminders.schedule(updated)
        }
    }

    func rsvp(_ answer: RsvpAnswer, to message: ChatMessage) async {
        await perform { client in
            let updated = try await client.rsvp(roomId: message.roomId, messageId: message.id, answer: answer)
            self.timelines[message.roomId]?.update(updated)
            EventReminders.schedule(updated)
        }
    }

    /// Makes a group with its people, name, photo, description and settings in one call; the core
    /// checks the whole draft before the room exists.
    func createGroup(_ draft: GroupDraft) async throws -> RoomInfo? {
        guard let client else { return nil }
        let room = try await client.createGroup(draft: draft)
        await refreshRooms()
        return room
    }

    func setRoomSettings(_ roomId: String, _ edit: SettingsEdit) async throws {
        _ = try await client?.setRoomSettings(roomId: roomId, edit: edit)
        await refreshRooms()
    }

    func setRoomDescription(_ roomId: String, _ text: String) async throws {
        _ = try await client?.setRoomDescription(roomId: roomId, description: text)
        await refreshRooms()
    }

    func renameRoom(_ roomId: String, _ title: String) async throws {
        _ = try await client?.renameRoom(roomId: roomId, title: title)
        await refreshRooms()
    }

    /// Sets the room's photo from a picked image, cropped to its centre square under 64 KB.
    func setRoomPhoto(_ roomId: String, from data: Data) async throws {
        let jpeg = try ProfilePhoto.jpeg(from: data)
        _ = try await client?.setRoomPhoto(roomId: roomId, bytes: jpeg)
        await refreshRooms()
    }

    func roomPhoto(_ roomId: String) async -> Data? {
        (try? await client?.roomPhoto(roomId: roomId)) ?? nil
    }

    func safetyNumber(of deviceId: String) async -> String? {
        try? await client?.safetyNumber(deviceId: deviceId)
    }

    func setVerified(_ deviceId: String, _ verified: Bool) async throws {
        try await client?.setVerified(deviceId: deviceId, verified: verified)
        await refreshRooms()
    }

    /// The messages of a room that carry one kind of thing, for the room's media, files, voice,
    /// links and polls.
    func shared(_ kind: SharedKind, in roomId: String) async -> [ChatMessage] {
        (try? await client?.sharedInRoom(roomId: roomId, kind: kind)) ?? []
    }

    /// Leaves a room: its messages stop and its keys are deleted on this device. The room's only
    /// admin names a successor, who receives the admin role and this device's open join requests
    /// before it goes.
    func leaveRoom(_ roomId: String, handingOverTo successor: MemberInfo? = nil) async throws {
        if let successor {
            try await client?.leaveRoomHandingOver(roomId: roomId, successorDeviceId: successor.deviceId)
        } else {
            try await client?.leaveRoom(roomId: roomId)
        }
        if selectedRoom == roomId { selectedRoom = nil }
        await refreshRooms()
        await refreshPending()
    }

    func setAdmin(_ member: MemberInfo, in roomId: String, _ admin: Bool) async throws {
        _ = try await client?.setAdmin(roomId: roomId, deviceId: member.deviceId, admin: admin)
        await refreshRooms()
    }

    func removeMember(_ member: MemberInfo, from roomId: String) async throws {
        try await client?.removeMember(roomId: roomId, deviceId: member.deviceId)
        await refreshRooms()
    }
}

extension SettingsEdit {
    /// An edit that changes only the settings it names.
    static func changing(
        adminsOnly: Bool? = nil, disappearingSecs: UInt32? = nil, shareHistory: Bool? = nil, approval: Bool? = nil
    ) -> SettingsEdit {
        SettingsEdit(
            adminsOnly: adminsOnly, disappearingSecs: disappearingSecs, shareHistory: shareHistory, approval: approval,
            maxMembers: nil, agentBurst: nil
        )
    }
}
