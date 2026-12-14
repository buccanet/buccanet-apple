import SwiftUI

/// Search inside one room, over its conversation: the field, where the current match stands among
/// all of them, steps to the older and newer match, and a jump to a date. It starts at the newest
/// match; each step moves the list to its message through the timeline, which reads the pages it
/// needs and leaves the rest of the history as it was.
struct RoomSearchBar: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let room: RoomInfo
    let timeline: Timeline
    let close: () -> Void
    @State private var query = ""
    @State private var hits: [SearchHit] = []
    @State private var index: Int?
    @State private var picksDate = false
    @FocusState private var focused: Bool

    private static let pause = Duration.milliseconds(200)

    var body: some View {
        HStack(spacing: Space.sm) {
            Image(systemName: "magnifyingglass").foregroundStyle(theme.palette.muted)
            TextField(ChatWording.search(room), text: $query)
                .textFieldStyle(.plain)
                .focused($focused)
                .onSubmit { step(-1) }
                .accessibilityIdentifier("room-search-field")
            Text(position)
                .font(theme.level(.meta).monospacedDigit())
                .foregroundStyle(theme.palette.muted)
                .fixedSize()
                .accessibilityIdentifier("room-search-count")
            stepButton("chevron.up", label: "Older match", by: -1).disabled((index ?? 0) <= 0)
            stepButton("chevron.down", label: "Newer match", by: 1).disabled(index.map { $0 >= hits.count - 1 } ?? true)
            Button { picksDate = true } label: { Image(systemName: "calendar") }
                .buttonStyle(.borderless)
                .accessibilityLabel("Go to a date")
                .accessibilityIdentifier("room-search-date")
            Button("Done", action: close).buttonStyle(.borderless).accessibilityIdentifier("room-search-done")
        }
        .font(theme.level(.body))
        .padding(.horizontal, Space.md)
        .padding(.vertical, Space.sm)
        .background(theme.palette.quietFill)
        .onAppear { focused = true }
        .onKeyPress(.escape) {
            close()
            return .handled
        }
        .task(id: query) { await find() }
        .sheet(isPresented: $picksDate) { DateJumpSheet(room: room, timeline: timeline).themed() }
    }

    /// "3 of 12" once there are matches, "No matches" for a query that found none.
    private var position: String {
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return "" }
        guard let index, !hits.isEmpty else { return String(localized: "No matches") }
        return String(localized: "\(index + 1) of \(hits.count)")
    }

    private func stepButton(_ symbol: String, label: LocalizedStringKey, by offset: Int) -> some View {
        Button { step(offset) } label: { Image(systemName: symbol) }
            .buttonStyle(.borderless)
            .accessibilityLabel(label)
            .accessibilityIdentifier(offset < 0 ? "room-search-older" : "room-search-newer")
    }

    private func find() async {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            hits = []
            index = nil
            return
        }
        try? await Task.sleep(for: Self.pause)
        guard !Task.isCancelled else { return }
        hits = await session.search(trimmed, in: room.roomId)
        index = hits.isEmpty ? nil : hits.count - 1
        await show()
    }

    private func step(_ offset: Int) {
        guard let index, hits.indices.contains(index + offset) else { return }
        self.index = index + offset
        Task { await show() }
    }

    private func show() async {
        guard let index, hits.indices.contains(index) else { return }
        await timeline.jump(to: hits[index].message.id)
    }
}

/// Picks a day of the room's history and moves to the message nearest to it.
private struct DateJumpSheet: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    let room: RoomInfo
    let timeline: Timeline
    @State private var day = Date.now
    @State private var empty = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("Day", selection: $day, in: ...Date.now, displayedComponents: .date)
                        .datePickerStyle(.graphical)
                        .accessibilityIdentifier("room-search-day")
                } footer: {
                    if empty { ErrorText(String(localized: "This room holds no messages yet.")) }
                }
                .themedRows()
            }
            .themedList()
            .themedTitle("Go to a date")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Go", action: go).accessibilityIdentifier("room-search-go") }
            }
        }
        .macSheet(width: 380, height: 440)
    }

    /// The first message of the day, or the closest one when the day has none.
    private func go() {
        Task {
            let start = Calendar.current.startOfDay(for: day)
            guard let id = await session.messageNear(start, in: room.roomId) else {
                empty = true
                return
            }
            dismiss()
            await timeline.jump(to: id)
        }
    }
}

/// Opens the search of the room on screen, for the Mac's Find menu item (Command F).
struct FindInRoomKey: FocusedValueKey {
    typealias Value = () -> Void
}

extension FocusedValues {
    var findInRoom: (() -> Void)? {
        get { self[FindInRoomKey.self] }
        set { self[FindInRoomKey.self] = newValue }
    }
}
