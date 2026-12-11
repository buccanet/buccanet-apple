import SwiftUI

/// Writes a poll: a question, 2 to 12 options added and removed in place, and whether several
/// answers count. Send waits until the question and two different options are written.
struct PollComposer: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    let room: RoomInfo
    @State private var question = ""
    @State private var options: [PollDraftOption] = [PollDraftOption(), PollDraftOption()]
    @State private var multiple = false
    @State private var sending = false
    @FocusState private var focused: UUID?

    var body: some View {
        NavigationStack {
            GroupedList {
                Section {
                    TextField("Ask a question", text: $question, axis: .vertical)
                        .accessibilityIdentifier("poll-question")
                } header: {
                    SectionTitle("Question")
                }
                .themedRows()
                Section {
                    ForEach($options) { $option in optionRow($option) }
                    if options.count < PollDraft.maxOptions {
                        Button { add() } label: { RowLabel("Add option", systemImage: "plus.circle") }
                            .rowButton()
                            .accessibilityIdentifier("poll-add-option")
                    }
                } header: {
                    SectionTitle("Options")
                } footer: {
                    SectionFooter("From 2 to 12 options.")
                }
                .themedRows()
                Section {
                    Toggle("Allow several answers", isOn: $multiple).accessibilityIdentifier("poll-multiple")
                }
                .themedRows()
            }
            .themedList()
            .themedTitle("New poll")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send", action: send)
                        .disabled(!PollDraft.ready(question: question, options: options.map(\.text)) || sending)
                        .accessibilityIdentifier("poll-send")
                }
            }
        }
        .noticeBar()
        .macSheet(width: 460, height: 600)
    }

    private func optionRow(_ option: Binding<PollDraftOption>) -> some View {
        let index = options.firstIndex { $0.id == option.wrappedValue.id } ?? 0
        return HStack {
            TextField(String(localized: "Option \(index + 1)"), text: option.text)
                .focused($focused, equals: option.wrappedValue.id)
                .accessibilityIdentifier("poll-option-field")
            if options.count > PollDraft.minOptions {
                Button { remove(option.wrappedValue.id) } label: {
                    Image(systemName: "minus.circle.fill").foregroundStyle(theme.palette.error)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: "Remove option \(index + 1)"))
            }
        }
    }

    private func add() {
        let option = PollDraftOption()
        options.append(option)
        focused = option.id
    }

    private func remove(_ id: UUID) {
        options.removeAll { $0.id == id }
    }

    private func send() {
        sending = true
        let (text, choices) = PollDraft.cleaned(question: question, options: options.map(\.text))
        Task {
            if await session.queuePoll(text, options: choices, multiple: multiple, in: room.roomId) { dismiss() }
            sending = false
        }
    }
}

/// One option being written, with an id of its own so a removal keeps the others' text in place.
struct PollDraftOption: Identifiable {
    let id = UUID()
    var text = ""
}

/// The rules a poll keeps before it is sent.
enum PollDraft {
    static let minOptions = 2
    static let maxOptions = 12

    /// The question and the options without blanks around them, empty options dropped.
    static func cleaned(question: String, options: [String]) -> (String, [String]) {
        let trimmed = options.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        return (question.trimmingCharacters(in: .whitespacesAndNewlines), trimmed)
    }

    /// A question, and 2 to 12 options that differ from each other.
    static func ready(question: String, options: [String]) -> Bool {
        let (text, choices) = cleaned(question: question, options: options)
        let distinct = Set(choices.map { $0.lowercased() }).count == choices.count
        return !text.isEmpty && (minOptions...maxOptions).contains(choices.count) && distinct
    }
}
