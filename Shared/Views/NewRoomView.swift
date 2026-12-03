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
                TextField("Name", text: $title).accessibilityIdentifier("room-title")
                Toggle("Approve each join", isOn: $approval)
                Stepper("Member limit: \(maxMembers)", value: $maxMembers, in: 2...1000)
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle("New room")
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
                self.error = error.localizedDescription
                busy = false
            }
        }
    }
}
