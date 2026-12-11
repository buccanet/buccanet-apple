import SwiftUI

/// Makes a group in steps: the people, then the name, photo and description, then the settings.
/// Back keeps every choice, and Create makes the room with all of it at once and opens it.
struct NewGroupView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    let onCreated: (String) -> Void
    @State private var form = GroupForm()
    @State private var path: [GroupStep] = []
    @State private var error: String?
    @State private var busy = false

    var body: some View {
        NavigationStack(path: $path) {
            GroupPeopleStep(form: form) { path.append(.details) }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("cancel-group") }
                }
                .navigationDestination(for: GroupStep.self) { step in
                    switch step {
                    case .details: GroupDetailsStep(form: form) { path.append(.settings) }
                    case .settings: GroupSettingsStep(form: form, busy: busy, error: error, create: create)
                    }
                }
        }
        .interactiveDismissDisabled(busy)
        .macSheet(width: 460, height: 600)
    }

    private func create() {
        busy = true
        Task {
            do {
                if let room = try await session.createGroup(form.draft) { onCreated(room.roomId) }
                dismiss()
            } catch {
                self.error = ErrorWording.message(for: error)
                busy = false
            }
        }
    }
}

enum GroupStep: Hashable {
    case details
    case settings
}
