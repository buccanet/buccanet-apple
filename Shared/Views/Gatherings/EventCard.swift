import SwiftUI

/// An event in the conversation: its title, when it takes place in the person's time zone, where,
/// what it is about, how many go, maybe go or declined, and the person's own answer. The author
/// can edit it or cancel it; a cancelled event says so and takes no more answers.
struct EventCard: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let message: ChatMessage
    let event: EventView
    @State private var editing = false
    @State private var cancelling = false

    var body: some View {
        let info = event.info
        VStack(alignment: .leading, spacing: Space.sm) {
            Label { Text(verbatim: info.title).font(theme.level(.body, .semibold)).strikethrough(info.cancelled) } icon: { Image(systemName: "calendar") }
                .foregroundStyle(ink)
            Text(verbatim: EventTime.span(info)).font(theme.level(.secondary)).foregroundStyle(ink)
            if let location = info.location, !location.isEmpty {
                Label(location, systemImage: "mappin.and.ellipse").font(theme.level(.secondary)).foregroundStyle(ink.opacity(0.85))
            }
            if let text = info.description, !text.isEmpty {
                Text(verbatim: text).font(theme.level(.secondary)).foregroundStyle(ink.opacity(0.85))
            }
            if info.cancelled {
                Text("This event was cancelled").font(theme.level(.small, .semibold)).foregroundStyle(ink)
            } else {
                counts
                answers
            }
            if message.own && !info.cancelled && message.seq > 0 { authorActions }
        }
        .frame(minWidth: 220, alignment: .leading)
        .sheet(isPresented: $editing) { EventComposer(room: nil, editing: message).themed() }
        .confirmationDialog("Cancel this event?", isPresented: $cancelling, titleVisibility: .visible) {
            Button("Cancel event", role: .destructive) { cancel() }
            Button("Keep it", role: .cancel) {}
        }
    }

    private var ink: Color { message.own && !theme.terminal ? theme.palette.onAction : theme.palette.ink }

    private var counts: some View {
        Text("\(event.going.count) going · \(event.maybe.count) maybe · \(event.declined.count) declined")
            .font(theme.level(.small))
            .monospacedDigit()
            .foregroundStyle(ink.opacity(0.8))
            .accessibilityIdentifier("event-counts")
    }

    private var answers: some View {
        HStack(spacing: Space.xs) {
            answer(.going, "Going")
            answer(.maybe, "Maybe")
            answer(.declined, "Can't go")
        }
    }

    private func answer(_ value: RsvpAnswer, _ title: LocalizedStringKey) -> some View {
        let on = event.mine == value
        return Button {
            Task { await session.rsvp(on ? .none : value, to: message) }
        } label: {
            Text(title)
                .font(theme.level(.small, on ? .bold : .medium))
                .foregroundStyle(on ? (message.own ? theme.palette.action : theme.palette.onAction) : ink)
                .padding(.horizontal, Space.sm)
                .frame(minHeight: Size.touch - Space.md)
                .background(on ? ink : ink.opacity(0.12), in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(message.seq == 0)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("rsvp-\(value)")
    }

    private var authorActions: some View {
        HStack {
            Button("Edit") { editing = true }.accessibilityIdentifier("event-edit")
            Spacer()
            Button("Cancel event") { cancelling = true }.accessibilityIdentifier("event-cancel")
        }
        .font(theme.level(.small, .semibold))
        .foregroundStyle(ink)
        .buttonStyle(.plain)
    }

    private func cancel() {
        var info = event.info
        info.cancelled = true
        Task { _ = await session.updateEvent(message, to: info) }
    }
}
