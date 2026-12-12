import SwiftUI

/// A new question for a poll the person asked, within the edit window. The options stay, so the
/// votes already given still count, and the poll shows as edited.
struct PollQuestionSheet: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    let message: ChatMessage
    @State private var question: String
    @State private var saving = false

    init(message: ChatMessage) {
        self.message = message
        _question = State(initialValue: message.poll?.question ?? "")
    }

    private var cleaned: String { question.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            GroupedList {
                Section {
                    TextField("Ask a question", text: $question, axis: .vertical)
                        .accessibilityIdentifier("poll-edit-question")
                } header: {
                    SectionTitle("Question")
                } footer: {
                    SectionFooter("The options and the votes already given stay.")
                }
                .themedRows()
            }
            .themedList()
            .themedTitle("Edit poll")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(cleaned.isEmpty || cleaned == message.poll?.question || saving)
                        .accessibilityIdentifier("poll-edit-save")
                }
            }
        }
        .noticeBar()
        .macSheet(width: 420, height: 300)
    }

    private func save() {
        saving = true
        Task {
            if await session.editPoll(message, question: cleaned) { dismiss() }
            saving = false
        }
    }
}
