import SwiftUI
#if os(iOS)
import UIKit
#endif

/// Chooses the rooms to forward messages to, with a search, then sends them, each marked as
/// forwarded, attachments with their caption. Send names how many rooms it goes to, so a wrong
/// choice shows before it goes.
struct ForwardSheet: View {
    @Environment(Session.self) private var session
    @Environment(ConversationController.self) private var controller
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    let messages: [ChatMessage]
    @State private var query = ""
    @State private var chosen: Set<String> = []
    @State private var sending = false

    private var rooms: [RoomInfo] {
        let words = query.lowercased().split(separator: " ")
        return session.rooms.filter { room in
            guard room.mayWrite else { return false }
            let name = (session.displayName(room) ?? "").lowercased()
            return words.allSatisfy { name.contains($0) }
        }
    }

    var body: some View {
        NavigationStack {
            GroupedList {
                Section {
                    ForEach(rooms, id: \.roomId) { room in row(room) }
                } footer: {
                    // The core sends the bytes with the caption, as one message.
                    if messages.contains(where: { !$0.attachments.isEmpty }) {
                        SectionFooter("Photos, videos, voice messages and files go with their caption.")
                    }
                }
                .themedRows()
            }
            .themedList()
            .searchable(text: $query, prompt: Text("Search rooms"))
            .themedTitle(messages.count == 1 ? "Forward message" : "Forward \(messages.count) messages")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(chosen.count > 1 ? String(localized: "Send to \(chosen.count) rooms") : String(localized: "Send")) { send() }
                        .disabled(chosen.isEmpty || sending)
                        .accessibilityIdentifier("forward-send")
                }
            }
        }
        .noticeBar()
        .macSheet(width: 440, height: 560)
    }

    private func row(_ room: RoomInfo) -> some View {
        let on = chosen.contains(room.roomId)
        return Button {
            if on { chosen.remove(room.roomId) } else { chosen.insert(room.roomId) }
        } label: {
            HStack(spacing: Space.md) {
                SelectionMark(picked: on)
                Text(verbatim: session.displayName(room) ?? String(localized: "Untitled room"))
                    .font(theme.level(.body))
                    .foregroundStyle(theme.palette.ink)
                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("forward-room")
    }

    private func send() {
        sending = true
        Task {
            if await controller.forward(messages, to: Array(chosen)) {
                controller.endSelecting()
                session.notice = chosen.count == 1 ? String(localized: "Forwarded") : String(localized: "Forwarded to \(chosen.count) rooms")
                dismiss()
            }
            sending = false
        }
    }
}

/// How far each other member got with one of the person's messages: read, delivered, or not yet.
/// It reads the core again as ticks move.
struct MessageInfoSheet: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    let message: ChatMessage
    let room: RoomInfo
    @State private var receipts: [Receipt] = []

    private var live: ChatMessage {
        session.timelines[message.roomId]?.entries.message(message.id) ?? message
    }

    var body: some View {
        NavigationStack {
            GroupedList {
                Section {
                    LabeledContent("Sent", value: MessageTime.date(message.at)?.formatted(date: .abbreviated, time: .shortened) ?? "")
                    if let edited = message.editedAt.flatMap(MessageTime.date) {
                        LabeledContent("Edited", value: edited.formatted(date: .abbreviated, time: .shortened))
                    }
                }
                .themedRows()
                group("Read by", receipts.filter(\.read), mark: .read)
                group("Delivered to", receipts.filter { $0.received && !$0.read }, mark: .delivered)
                group("Not delivered yet", receipts.filter { !$0.received }, mark: .sent)
            }
            .themedList()
            .themedTitle("Message info")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .task(id: live.delivery) { receipts = await session.receipts(of: live) }
        .macSheet(width: 420, height: 480)
    }

    @ViewBuilder
    private func group(_ title: LocalizedStringResource, _ members: [Receipt], mark: Delivery) -> some View {
        if !members.isEmpty {
            Section {
                ForEach(members, id: \.deviceId) { receipt in
                    HStack {
                        VStack(alignment: .leading, spacing: Space.xs / 2) {
                            Text(verbatim: receipt.name).font(theme.level(.body)).foregroundStyle(theme.palette.ink)
                            if let when = ReceiptTime.line(receipt, mark) {
                                Text(verbatim: when).font(theme.level(.meta)).foregroundStyle(theme.palette.muted)
                            }
                        }
                        Spacer()
                        DeliveryMark(delivery: mark).foregroundStyle(theme.palette.muted)
                    }
                    .accessibilityIdentifier("receipt-row")
                }
            } header: {
                SectionTitle(title)
            }
            .themedRows()
        }
    }
}

/// When a member received or read one of the person's messages, as the info lists it.
enum ReceiptTime {
    static func line(_ receipt: Receipt, _ mark: Delivery) -> String? {
        let ms = mark == .read ? receipt.readAtMs : receipt.receivedAtMs
        guard let ms else { return nil }
        let when = Date(timeIntervalSince1970: TimeInterval(ms) / 1000).formatted(date: .abbreviated, time: .shortened)
        return mark == .read ? String(localized: "Read \(when)") : String(localized: "Delivered \(when)")
    }
}

/// A message's text in a view that selects part of it with the system's handles and loupe, from
/// Select text on the iPhone.
struct SelectTextSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    let text: String

    var body: some View {
        NavigationStack {
            SelectableText(text: text, font: theme.level(.body), ink: theme.palette.ink)
                .padding(Space.lg)
                .background(theme.palette.ground)
            .themedTitle("Select text")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}

#if os(iOS)
/// A read only text view: the system's selection handles, loupe and edit menu on part of a text.
private struct SelectableText: UIViewRepresentable {
    let text: String
    let font: Font
    let ink: Color

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.isEditable = false
        view.isSelectable = true
        view.backgroundColor = .clear
        view.adjustsFontForContentSizeCategory = true
        view.font = UIFont.preferredFont(forTextStyle: .body)
        view.dataDetectorTypes = [.link, .phoneNumber]
        view.accessibilityIdentifier = "selectable-text"
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        view.text = text
        view.textColor = UIColor(ink)
    }
}
#else
private struct SelectableText: View {
    let text: String
    let font: Font
    let ink: Color

    var body: some View {
        ScrollView {
            Text(verbatim: text).font(font).foregroundStyle(ink).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
#endif
