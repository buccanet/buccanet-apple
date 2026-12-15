import Foundation

/// The person behind this device: contacts, direct chats, invitations and the person's devices.
extension Session {
    func refreshPeople() async {
        guard let client else { return }
        contacts = await client.contacts()
        blocked = await client.blocked()
        devices = await client.devices()
        await refreshInvitations()
    }

    /// A change to the contacts may block or unblock someone, which `contacts()` leaves out, so the
    /// blocked persons are read again.
    func applyPeople(_ event: ClientEvent) async {
        switch event {
        case let .contactsUpdated(contacts):
            self.contacts = contacts
            blocked = await client?.blocked() ?? []
        case let .devicesUpdated(devices):
            self.devices = devices
        case .invited:
            await refreshInvitations()
        default:
            break
        }
    }

    func refreshInvitations() async {
        guard let client else { return }
        invitations = await client.invitations()
    }

    /// The link that adds this person as a contact; it names the mailbox invitations reach.
    func contactLink() async throws -> String {
        guard let client else { return "" }
        return try await client.contactLink()
    }

    func addContact(personId: String) async throws {
        guard let client else { return }
        contacts = try await client.addContact(personId: personId)
    }

    func removeContact(_ personId: String) async throws {
        guard let client else { return }
        contacts = try await client.removeContact(personId: personId)
    }

    func contact(for member: MemberInfo) -> Contact? {
        guard let personId = member.personId else { return nil }
        return contacts.first { $0.personId == personId }
    }

    /// True for a member that is one of this person's own devices.
    func isOwnDevice(_ member: MemberInfo) -> Bool {
        member.deviceId == me?.deviceId || devices.contains { $0.deviceId == member.deviceId }
    }

    /// Sends a contact of the person into a room as a card; it shows at once.
    func shareContact(_ personId: String, in roomId: String) async -> Bool {
        await perform { client in
            self.timelines[roomId]?.show(queued: try await client.queueContact(roomId: roomId, personId: personId))
        }
    }

    /// Adds the person a card shows as a contact, from the card itself.
    func addSharedContact(_ message: ChatMessage) async {
        await perform { client in
            self.contacts = try await client.addSharedContact(roomId: message.roomId, messageId: message.id)
        }
    }

    /// Opens the direct chat with a person, the one this device has or a new one, and shows it.
    func openDirect(_ personId: String) async throws {
        guard let client else { return }
        let room = try await client.openDirect(personId: personId)
        await refreshRooms()
        selectedRoom = room.roomId
    }

    /// Opens the direct chat with a message's author, the core putting the message in its draft
    /// as the quote the next send answers.
    func openPrivateReply(_ message: ChatMessage) async {
        var opened: String?
        guard await perform({ client in
            opened = try await client.openPrivateReply(roomId: message.roomId, messageId: message.id).roomId
        }), let opened else { return }
        await refreshRooms()
        selectedRoom = opened
    }

    /// Invites contacts into a room; each invitation waits in the person's sealed mailbox.
    func inviteContacts(_ personIds: [String], to roomId: String) async throws {
        guard let client else { return }
        try await client.inviteContacts(roomId: roomId, persons: personIds)
    }

    /// Accepts or declines an invitation. One whose room is gone, such as a direct chat its
    /// person deleted before it was answered, is cleared by the core; the list drops it and a
    /// sentence says the room or chat no longer exists. One whose accept failed otherwise, as
    /// without a network, stays in the core and in the list.
    func answer(_ invitation: Invitation, accept: Bool) async throws {
        guard let client else { return }
        if accept {
            do {
                try await client.acceptInvitation(letterId: invitation.letterId)
            } catch let error where InvitationWording.gone(error) {
                await refreshInvitations()
                notice = InvitationWording.goneSentence(invitation)
                return
            } catch {
                // Any other failure, such as no network, leaves the invitation to accept again.
                await refreshInvitations()
                throw error
            }
            notice = String(localized: "Invitation accepted. The room opens once \(invitation.name) lets you in.")
        } else {
            try await client.declineInvitation(letterId: invitation.letterId)
        }
        await refreshInvitations()
    }

    /// The link that adds a new device to this person.
    func linkDevice() async throws -> String {
        guard let client else { return "" }
        return try await client.linkDevice()
    }

    /// Asks to join a person's devices; returns the code this screen shows.
    func joinAsDevice(link: String) async throws -> String {
        guard let client else { return "" }
        return try await client.joinAsDevice(link: link)
    }

    func unlinkDevice(_ deviceId: String) async throws {
        guard let client else { return }
        try await client.unlinkDevice(deviceId: deviceId)
        devices = await client.devices()
        await refreshRooms()
    }

    /// Who can answer a join request: this person, and the room's other admins when it has some.
    func waitingLine(_ request: PendingJoin) -> String {
        guard let room = rooms.first(where: { $0.roomId == request.roomId }) else { return String(localized: "Waiting for you") }
        let mine = myDevices(in: room)
        let otherAdmins = room.members.contains { $0.admin && !mine.contains($0.deviceId) }
        return otherAdmins ? String(localized: "Waiting for you or another admin") : String(localized: "Waiting for you")
    }

    /// Devices waiting in the person's devices room, each with the code its screen shows.
    var waitingDevices: [PendingJoin] {
        pending.filter { $0.code != nil }
    }

    /// The name a room shows: its title, or for a direct chat the other person, from the members
    /// once that person joined and from the contacts before.
    func displayName(_ room: RoomInfo) -> String? {
        if let name = room.name { return name }
        guard let peer = room.peer else { return nil }
        return contacts.first { $0.personId == peer }?.name
    }
}
