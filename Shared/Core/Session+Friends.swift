import Foundation

/// Adding friends and blocking persons: one time friend names, contact links, and blocks that
/// every device of this person keeps.
extension Session {
    /// Leaves this person's card on the relay under a friend name such as `@funnyMonkey`; the first
    /// device that claims it within 10 minutes adds this person.
    func createHandle() async throws -> Handle? {
        guard let client else { return nil }
        return try await client.createHandle()
    }

    /// Adds the person behind a friend name or a contact link, and returns that person, or nil when
    /// the person already was a contact.
    func addFriend(_ target: FriendTarget) async throws -> Contact? {
        guard let client else { return nil }
        let before = Set(contacts.map(\.personId))
        switch target {
        case let .link(link): contacts = try await client.addContactLink(link: link)
        case let .name(name): contacts = try await client.claimHandle(name: name)
        }
        blocked = await client.blocked()
        return contacts.first { !before.contains($0.personId) }
    }

    /// Blocks a person on every device of this person: its invitations are deleted unread, and it
    /// leaves the contacts.
    func block(_ personId: String, name: String) async throws {
        guard let client else { return }
        contacts = try await client.block(personId: personId)
        blocked = await client.blocked()
        notice = "\(name) is blocked. Your devices delete \(name)'s invitations on arrival."
    }

    /// Lifts a block; a person that was a contact when blocked is one again.
    func unblock(_ person: Contact) async throws {
        guard let client else { return }
        contacts = try await client.unblock(personId: person.personId)
        blocked = await client.blocked()
        let again = contacts.contains { $0.personId == person.personId }
        notice = again ? "\(person.name) is unblocked and one of your contacts again." : "\(person.name) is unblocked."
    }

    /// The blocked person behind a member, when its person is blocked.
    func blockedPerson(of member: MemberInfo) -> Contact? {
        guard let personId = member.personId else { return nil }
        return blocked.first { $0.personId == personId }
    }
}
