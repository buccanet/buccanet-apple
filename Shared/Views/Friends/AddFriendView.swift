import SwiftUI

/// Add a friend: share a one time name, show the contact code, or add someone by the name they
/// shared, their code or their link. Message on the friend just added opens the direct chat.
struct AddFriendView: View {
    @Environment(Session.self) private var session
    @State private var adder = FriendAdder()
    /// Closes the Contacts sheet once Message opened a direct chat.
    let close: () -> Void

    var body: some View {
        ScrollViewReader { proxy in
            GroupedList {
                FriendNameSection()
                ContactCodeSection()
                AddByNameSection(adder: adder, message: message)
                takeCode
            }
            .themedList()
            .themedTitle("Add a friend")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done", action: close).accessibilityIdentifier("add-friend-done") }
            }
            .onChange(of: adder.added?.personId) {
                withAnimation { proxy.scrollTo(AddedFriend.anchor, anchor: .center) }
            }
        }
    }

    /// The iPhone scans a friend's code when its camera can; the Mac and an iPhone that can't paste the link.
    @ViewBuilder
    private var takeCode: some View {
        #if os(iOS)
        if ScanCodeSection.supported { ScanCodeSection(adder: adder) }
        PasteLinkSection(adder: adder, cannotScan: !ScanCodeSection.supported)
        #else
        PasteLinkSection(adder: adder)
        #endif
    }

    private func message(_ contact: Contact) {
        Task {
            do {
                try await session.openDirect(contact.personId)
                close()
            } catch {
                adder.error = ErrorWording.message(for: error)
            }
        }
    }
}
