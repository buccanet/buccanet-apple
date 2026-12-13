import SwiftUI

/// Writes a poll: a question, 2 to 12 options added and removed in place, whether several
/// answers count, and when it closes if the person sets a deadline. Send waits until the
/// question and two different options are written and the deadline is still ahead.
struct PollComposer: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    let room: RoomInfo
    @State private var question = ""
    @State private var options: [PollDraftOption] = [PollDraftOption(), PollDraftOption()]
    @State private var multiple = false
    @State private var deadline = false
    @State private var closes = PollDraft.defaultDeadline()
    @State private var sending = false
    @FocusState private var focused: UUID?

    var body: some View {
        NavigationStack {
            GroupedList {
                questionSection
                optionsSection
                answersSection
            }
            .themedList()
            .themedTitle("New poll")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send", action: send)
                        .disabled(!ready || sending)
                        .accessibilityIdentifier("poll-send")
                }
            }
        }
        .noticeBar()
        .macSheet(width: 460, height: 600)
    }

    private var questionSection: some View {
        Section {
            TextField("Ask a question", text: $question, axis: .vertical)
                .accessibilityIdentifier("poll-question")
        } header: {
            SectionTitle("Question")
        }
        .themedRows()
    }

    private var optionsSection: some View {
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
    }

    private var answersSection: some View {
        Section {
            Toggle("Allow several answers", isOn: $multiple).accessibilityIdentifier("poll-multiple")
            Toggle("Close at a set time", isOn: $deadline).accessibilityIdentifier("poll-deadline")
            if deadline {
                DatePicker("Closes", selection: $closes, in: PollDraft.deadlines())
                    #if os(macOS)
                    // The Mac edits the deadline in place; a click on the date also opens the
                    // system calendar, which a click beside it closes.
                    .datePickerStyle(.field)
                    #endif
                    // A field stepped past the range keeps a time out of it; the nearest allowed one
                    // takes its place, so the deadline always holds.
                    .onChange(of: closes) { closes = PollDraft.clamped(closes) }
                    .accessibilityIdentifier("poll-deadline-date")
            }
        } footer: {
            if deadline { SectionFooter("Votes stop at this time and the results stay.") }
        }
        .themedRows()
    }

    private var ready: Bool {
        PollDraft.ready(question: question, options: options.map(\.text)) && (!deadline || PollDraft.holds(closes))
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
            if await session.queuePoll(text, options: choices, multiple: multiple, closes: deadline ? closes : nil, in: room.roomId) {
                dismiss()
            }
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

    /// A deadline is at least a minute ahead and at most a year.
    static func deadlines(from now: Date = .now) -> ClosedRange<Date> {
        now.addingTimeInterval(60)...now.addingTimeInterval(365 * 24 * 3600)
    }

    /// A deadline the picker offered still holds while it lies ahead. The picker starts a minute
    /// out, so the earliest one stays good while the person finishes the poll.
    static func holds(_ deadline: Date, now: Date = .now) -> Bool {
        deadline > now
    }

    /// The allowed deadline nearest to `deadline`.
    static func clamped(_ deadline: Date, now: Date = .now) -> Date {
        let range = deadlines(from: now)
        return min(max(deadline, range.lowerBound), range.upperBound)
    }

    /// A day from now, on the hour, as the deadline offered first.
    static func defaultDeadline(from now: Date = .now) -> Date {
        let day = now.addingTimeInterval(24 * 3600)
        return Calendar.current.dateInterval(of: .hour, for: day)?.end ?? day
    }

    /// A question, and 2 to 12 options that differ from each other.
    static func ready(question: String, options: [String]) -> Bool {
        let (text, choices) = cleaned(question: question, options: options)
        let distinct = Set(choices.map { $0.lowercased() }).count == choices.count
        return !text.isEmpty && (minOptions...maxOptions).contains(choices.count) && distinct
    }
}
