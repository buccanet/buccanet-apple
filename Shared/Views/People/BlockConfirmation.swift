import SwiftUI

/// A person someone asked to block, waiting for the answer to the confirmation.
struct BlockTarget: Identifiable {
    let personId: String
    let name: String

    var id: String { personId }
}

private struct BlockConfirmation: ViewModifier {
    @Binding var target: BlockTarget?
    let block: (BlockTarget) -> Void

    func body(content: Content) -> some View {
        content.alert(
            target.map { String(localized: "Block \($0.name)?") } ?? "",
            isPresented: Binding(get: { target != nil }, set: { if !$0 { target = nil } }),
            presenting: target
        ) { person in
            Button("Block", role: .destructive) { block(person) }.accessibilityIdentifier("confirm-block")
            Button("Cancel", role: .cancel) {}.accessibilityIdentifier("cancel-block")
        } message: { person in
            Text(BlockConfirmationWording.explanation(person.name))
        }
    }
}

/// What blocking does, said the same wherever the person blocks someone.
enum BlockConfirmationWording {
    /// What blocking does, as the core does it: the person leaves the contacts and its invitations
    /// are deleted on arrival, while shared rooms stay.
    static func explanation(_ name: String) -> String {
        String(localized: """
            \(name) leaves your contacts, and your devices delete the invitations \(name) sends you on arrival. \
            \(name) gets no notice. The rooms you share stay as they are, with \(name)'s messages in them. \
            You can unblock \(name) from Contacts.
            """)
    }
}

extension View {
    /// Asks before blocking `target`, and says what blocking does.
    func blockConfirmation(_ target: Binding<BlockTarget?>, block: @escaping (BlockTarget) -> Void) -> some View {
        modifier(BlockConfirmation(target: target, block: block))
    }
}
