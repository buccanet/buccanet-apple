import SwiftUI

/// The last step of a new group: who gets in and how many, who writes, how long messages last and
/// what new members receive. Create makes the room with every choice of the steps before.
struct GroupSettingsStep: View {
    @Bindable var form: GroupForm
    let busy: Bool
    let error: String?
    let create: () -> Void

    var body: some View {
        GroupedList {
            Section {
                Toggle("Approve each join", isOn: $form.approval).accessibilityIdentifier("group-approval")
                Stepper("Member limit: \(form.maxMembers)", value: $form.maxMembers, in: 2...1000)
            } footer: {
                SectionFooter("With approval on, an admin lets in each person or agent who opens an invite link. The people you chose join once they accept.")
            }
            .themedRows()
            Section {
                Picker("Who can send messages", selection: $form.adminsOnly) {
                    Text("Everyone").tag(false)
                    Text("Only admins").tag(true)
                }
                .accessibilityIdentifier("group-admins-only")
                Picker("Disappearing messages", selection: $form.disappearingSecs) {
                    ForEach(DisappearingTime.choices, id: \.self) { Text(DisappearingTime.label($0)).tag($0) }
                }
                .accessibilityIdentifier("group-disappearing")
                Toggle("New members receive earlier messages", isOn: $form.shareHistory).accessibilityIdentifier("group-history")
            }
            .themedRows()
            if let error { ErrorText(error).themedRows() }
        }
        .themedList()
        .themedTitle("Settings")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                if busy {
                    ProgressView().controlSize(.small)
                } else {
                    Button("Create", action: create).accessibilityIdentifier("create-room")
                }
            }
        }
    }
}
