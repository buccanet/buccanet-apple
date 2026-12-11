import Observation

/// Adding someone from the Add a friend screen: a friend name or a contact link typed or pasted,
/// or a code scanned. It remembers the person the last add brought in, shown with Message.
@MainActor
@Observable
final class FriendAdder {
    var busy = false
    var error: String?
    var added: Contact?

    /// Adds the person behind `target`; true once it is done, so the field that held it empties.
    @discardableResult
    func add(_ target: FriendTarget, session: Session) async -> Bool {
        guard !busy else { return false }
        busy = true
        error = nil
        defer { busy = false }
        do {
            if let contact = try await session.addFriend(target) {
                added = contact
            } else {
                session.notice = String(localized: "This person is already one of your contacts.")
            }
            return true
        } catch {
            self.error = ErrorWording.message(for: error)
            return false
        }
    }

    /// What a scanned code holds: a contact link adds its person, anything else is refused.
    func scanned(_ text: String, session: Session) async {
        guard case let .link(link) = FriendTarget(text) else {
            error = String(localized: "This code holds no Buccanet contact link.")
            return
        }
        await add(.link(link), session: session)
    }
}
