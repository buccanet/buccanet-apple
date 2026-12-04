import SwiftUI

struct NewRoomView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    let onCreated: (String) -> Void
    @State private var title = ""
    @State private var approval = true
    @State private var maxMembers = 32
    @State private var error: String?
    @State private var busy = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $title).accessibilityIdentifier("room-title")
                } footer: {
                    SectionFooter("Everyone in the room sees its name, people and agents alike.")
                }
                .themedRows()
                Section {
                    Toggle("Approve each join", isOn: $approval)
                    Stepper("Member limit: \(maxMembers)", value: $maxMembers, in: 2...1000)
                } footer: {
                    SectionFooter("With approval on, an admin lets in each person or agent who opens an invite link.")
                }
                .themedRows()
                if let error { ErrorText(error).themedRows() }
            }
            .themedList()
            .themedTitle("New room")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    if busy {
                        ProgressView().controlSize(.small)
                    } else {
                        Button("Create", action: create).accessibilityIdentifier("create-room")
                    }
                }
            }
        }
        .interactiveDismissDisabled(busy)
        .macSheet(width: 440, height: 360)
    }

    private func create() {
        busy = true
        Task {
            do {
                if let room = try await session.createRoom(title: title, approval: approval, maxMembers: UInt32(maxMembers)) {
                    onCreated(room.roomId)
                }
                dismiss()
            } catch {
                self.error = ErrorWording.message(for: error)
                busy = false
            }
        }
    }
}
