import SwiftUI

/// A poll in the conversation: its question, whether one or several answers count, and each option
/// with its bar and count, which animate to the new values. The person's choices are marked; a tap
/// on a chosen option of a single choice poll takes the vote back. Closed, the results stay and the
/// options no longer answer. A poll with a deadline says when it closes and turns closed at that
/// moment. The author can close it; View votes lists who chose what.
struct PollCard: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let message: ChatMessage
    let poll: PollView
    @State private var showingVotes = false
    @State private var closing = false

    var body: some View {
        TimelineView(PollClock(deadline: PollTiming(poll: poll, now: .now).deadline)) { context in
            card(PollTiming(poll: poll, now: context.date))
        }
    }

    private func card(_ timing: PollTiming) -> some View {
        let top = max(poll.options.map(\.votes).max() ?? 0, 1)
        return VStack(alignment: .leading, spacing: Space.sm) {
            Text(verbatim: poll.question).font(theme.level(.body, .semibold)).foregroundStyle(ink)
            Text(timing.subtitle).font(theme.level(.small)).foregroundStyle(ink.opacity(0.75))
                .accessibilityIdentifier("poll-subtitle")
            // Options differ from each other, so their text names them.
            ForEach(Array(poll.options.enumerated()), id: \.element.text) { index, option in
                PollOptionRow(option: option, fraction: Double(option.votes) / Double(top), multiple: poll.multiple, ink: ink, closed: timing.closed) {
                    vote(index, closed: timing.closed)
                }
            }
            footer(closed: timing.closed)
        }
        .frame(minWidth: 220, alignment: .leading)
        .animation(.easeOut(duration: 0.3), value: poll.options.map(\.votes))
        .sheet(isPresented: $showingVotes) { PollVotesSheet(poll: poll).themed() }
        .confirmationDialog("Close this poll?", isPresented: $closing, titleVisibility: .visible) {
            Button("Close poll", role: .destructive) { Task { await session.closePoll(message) } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Nobody can vote once it is closed. The results stay.")
        }
    }

    private var ink: Color { message.own && !theme.terminal ? theme.palette.onAction : theme.palette.ink }

    private func footer(closed: Bool) -> some View {
        HStack {
            Button(String(localized: "\(poll.voters) votes · View votes")) { showingVotes = true }
                .font(theme.level(.small, .semibold))
                .foregroundStyle(ink)
                .buttonStyle(.plain)
                .accessibilityIdentifier("poll-votes")
            Spacer()
            if message.own && !closed && message.seq > 0 {
                Button("Close poll") { closing = true }
                    .font(theme.level(.small, .semibold))
                    .foregroundStyle(ink)
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("poll-close")
            }
        }
    }

    /// A single choice replaces the vote, or takes it back on the option chosen; a multiple
    /// choice adds or removes the option.
    private func vote(_ index: Int, closed: Bool) {
        guard !closed, message.seq > 0 else { return }
        var chosen = Set(poll.options.indices.filter { poll.options[$0].mine })
        if poll.multiple {
            if chosen.contains(index) { chosen.remove(index) } else { chosen.insert(index) }
        } else {
            chosen = chosen.contains(index) ? [] : [index]
        }
        Task { await session.vote(chosen.sorted().map(UInt32.init), in: message) }
    }
}

/// Whether a poll still takes votes at a moment, and what its subtitle says then.
struct PollTiming {
    let poll: PollView
    let now: Date

    var deadline: Date? { poll.closesAtMs.map { Date(timeIntervalSince1970: TimeInterval($0) / 1000) } }
    var closed: Bool { poll.closed || deadline.map { $0 <= now } == true }

    var subtitle: String {
        if closed { return String(localized: "Poll closed") }
        let choose = poll.multiple ? String(localized: "Choose one or more") : String(localized: "Choose one")
        guard let deadline else { return choose }
        let left = RelativeDateTimeFormatter().localizedString(for: deadline, relativeTo: now)
        return String(localized: "\(choose) · Closes \(left)")
    }
}

/// When a poll with a deadline redraws: each minute for the time left, then at the deadline
/// itself to close. A poll without one never needs to.
struct PollClock: TimelineSchedule {
    let deadline: Date?

    func entries(from start: Date, mode: TimelineScheduleMode) -> AnySequence<Date> {
        guard let deadline, start < deadline else { return AnySequence([start]) }
        return AnySequence(sequence(first: start) { date in
            guard date < deadline else { return nil }
            return min(date.addingTimeInterval(60), deadline)
        })
    }
}

private struct PollOptionRow: View {
    @Environment(\.theme) private var theme
    let option: PollOption
    let fraction: Double
    let multiple: Bool
    let ink: Color
    let closed: Bool
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            VStack(alignment: .leading, spacing: Space.xs) {
                HStack(spacing: Space.sm) {
                    Image(systemName: mark).foregroundStyle(ink)
                    Text(verbatim: option.text).font(theme.level(.secondary)).foregroundStyle(ink).multilineTextAlignment(.leading)
                    Spacer(minLength: Space.sm)
                    Text(verbatim: "\(option.votes)")
                        .font(theme.level(.secondary, .semibold))
                        .monospacedDigit()
                        .foregroundStyle(ink)
                        .contentTransition(.numericText(value: Double(option.votes)))
                }
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Capsule().fill(ink.opacity(0.15))
                        Capsule().fill(ink.opacity(option.mine ? 0.9 : 0.5)).frame(width: geometry.size.width * fraction)
                    }
                }
                .frame(height: 6)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(closed)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(option.mine ? .isSelected : [])
        .accessibilityIdentifier("poll-option")
    }

    private var mark: String {
        let shape = multiple ? "square" : "circle"
        return option.mine ? "checkmark.\(shape).fill" : shape
    }
}

/// Who chose each option, as the poll's members see it.
private struct PollVotesSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    let poll: PollView

    var body: some View {
        NavigationStack {
            GroupedList {
                ForEach(poll.options, id: \.text) { option in
                    Section {
                        ForEach(option.voters, id: \.self) { name in
                            Text(verbatim: name).font(theme.level(.body)).foregroundStyle(theme.palette.ink)
                        }
                        if option.voters.isEmpty {
                            Text("No votes").font(theme.level(.secondary)).foregroundStyle(theme.palette.muted)
                        }
                    } header: {
                        SectionTitle("\(option.text), \(option.votes)")
                    }
                    .themedRows()
                }
            }
            .themedList()
            .themedTitle("Votes")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .macSheet(width: 420, height: 480)
    }
}
