import SwiftUI

/// Writes an event, or changes one the person wrote: a title, a start and an optional end chosen
/// with the system's date and time pickers in the person's time zone, a place and a description.
struct EventComposer: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    let room: RoomInfo?
    var editing: ChatMessage?
    @State private var title = ""
    @State private var start = EventComposer.nextHour()
    @State private var hasEnd = false
    @State private var end = EventComposer.nextHour().addingTimeInterval(3_600)
    @State private var location = ""
    @State private var details = ""
    @State private var sending = false

    var body: some View {
        NavigationStack {
            GroupedList {
                Section {
                    TextField("Title", text: $title).accessibilityIdentifier("event-title")
                }
                .themedRows()
                Section {
                    DatePicker("Starts", selection: $start).accessibilityIdentifier("event-start")
                    Toggle("Ends at a set time", isOn: $hasEnd).accessibilityIdentifier("event-has-end")
                    if hasEnd {
                        DatePicker("Ends", selection: $end, in: start...).accessibilityIdentifier("event-end")
                    }
                } footer: {
                    SectionFooter("Times show in each member's own time zone. You get a reminder 30 minutes before.")
                }
                .themedRows()
                Section {
                    TextField("Place", text: $location).accessibilityIdentifier("event-location")
                    TextField("Description", text: $details, axis: .vertical).accessibilityIdentifier("event-description")
                }
                .themedRows()
            }
            .themedList()
            .themedTitle(editing == nil ? "New event" : "Edit event")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(editing == nil ? "Send" : "Save", action: save)
                        .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || sending)
                        .accessibilityIdentifier("event-send")
                }
            }
            .onAppear(perform: fill)
        }
        .noticeBar()
        .macSheet(width: 460, height: 560)
    }

    private var info: EventInfo {
        let blank = { (text: String) -> String? in
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        return EventInfo(
            title: title.trimmingCharacters(in: .whitespacesAndNewlines), startsAt: EventTime.text(start),
            endsAt: hasEnd ? EventTime.text(max(end, start)) : nil, location: blank(location), description: blank(details), cancelled: false
        )
    }

    /// An edit starts from what the event says now.
    private func fill() {
        guard let event = editing?.event?.info, title.isEmpty else { return }
        title = event.title
        start = EventTime.date(event.startsAt) ?? start
        if let ends = event.endsAt.flatMap(EventTime.date) { (hasEnd, end) = (true, ends) }
        location = event.location ?? ""
        details = event.description ?? ""
    }

    private func save() {
        sending = true
        Task {
            let saved = if let editing {
                await session.updateEvent(editing, to: info)
            } else if let room {
                await session.queueEvent(info, in: room.roomId)
            } else {
                false
            }
            if saved { dismiss() }
            sending = false
        }
    }

    /// The start an event proposes: the next full hour.
    private static func nextHour() -> Date {
        let calendar = Calendar.current
        let hour = calendar.dateInterval(of: .hour, for: .now)?.end ?? .now
        return calendar.date(byAdding: .hour, value: 1, to: hour) ?? hour
    }
}
