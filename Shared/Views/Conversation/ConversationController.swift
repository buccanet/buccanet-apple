import Foundation
import Observation

/// What one open conversation is doing besides showing messages: the draft and whether it answers
/// or edits a message, the message whose actions are open, the messages selected, the sheet on
/// screen and the deletion that can still be undone. Views read it from the environment and act
/// through it; it acts on messages through the session.
@MainActor
@Observable
final class ConversationController {
    let roomId: String
    /// Set when the conversation appears, from the environment.
    @ObservationIgnored weak var session: Session?
    /// The conversation's messages once read, for jumps to a quoted or pinned message.
    @ObservationIgnored weak var timeline: Timeline?

    var draft: String
    /// The message the next send answers, shown as a quote card above the composer.
    /// The message the next send answers; kept with the draft, so it comes back with it.
    var replyTo: Quote?
    /// Whether the person may write here; a member of a room where only admins write answers
    /// privately, so a swipe opens no reply bar.
    var mayWrite: Bool
    /// The message the composer edits; the draft waits in `keptDraft` meanwhile.
    private(set) var editing: ChatMessage?
    @ObservationIgnored private var keptDraft = ""
    /// The message whose actions are open, with what the person may do to it.
    var focused: FocusedMessage?
    /// The messages selected, by id; nil outside selection.
    private(set) var selection: [String: ChatMessage]?
    /// What the core allows for each message selected, read as it joins the selection.
    private(set) var selectionAllowed: [String: MessageActions] = [:]
    var sheet: ConversationSheet?
    /// A question asked in the conversation before a change: how long to pin, or how to delete.
    var question: ConversationQuestion?
    /// Messages deleted for the person, which Undo brings back for a few seconds.
    private(set) var undo: UndoDeletion?
    /// The preview of the draft's first link, once fetched; the person may remove it.
    private(set) var preview: LinkPreview?
    /// Links whose preview the person removed from this draft.
    @ObservationIgnored private var refusedPreviews: Set<String> = []
    @ObservationIgnored private var previewer: Task<Void, Never>?

    /// How long the draft waits after the last keystroke before the core keeps it.
    private static let draftPause = Duration.milliseconds(400)
    /// How long Undo stays after a deletion for the person.
    static let undoTime = Duration.seconds(5)
    /// The pending hand over of the draft to the core, put off while the person types.
    @ObservationIgnored private var draftSaver: Task<Void, Never>?
    /// The last send, which the next one waits for, so rapid sends keep their order.
    @ObservationIgnored private var sending: Task<Void, Never>?
    @ObservationIgnored private var undoTimer: Task<Void, Never>?

    init(room: RoomInfo) {
        roomId = room.roomId
        draft = room.draft ?? ""
        replyTo = room.draftReply
        mayWrite = room.mayWrite
    }

    // MARK: Draft and sending

    /// The room hears that the person types, and the core keeps the draft once typing pauses. An
    /// edit is no draft: it stays out of the room list.
    func draftChanged() {
        guard let session else { return }
        // The draft stops at the core's limit; a paste cut there says so. Cutting it changes it
        // again, which comes back here once more with the cut text.
        let capped = TextLimit.cap(draft)
        if capped.text != draft {
            draft = capped.text
            if capped.cut { session.notice = TextLimit.cutNotice }
            return
        }
        let (text, roomId) = (draft, roomId)
        session.setTyping(!Composer.isBlank(text), in: roomId)
        guard editing == nil else { return }
        followLink(in: text)
        draftSaver?.cancel()
        let quote = replyTo?.id
        draftSaver = Task {
            try? await Task.sleep(for: Self.draftPause)
            guard !Task.isCancelled else { return }
            await session.setDraft(text, replyTo: quote, in: roomId)
        }
    }

    /// The field empties at once and the text joins the outbox after the sends before it, as an
    /// answer when a quote is set, or saves an edit. A text the core refused comes back to an
    /// empty field.
    func send() {
        let text = draft
        guard !Composer.isBlank(text), let session else { return }
        if let editing {
            finishEditing(editing, text: text)
            return
        }
        draftSaver?.cancel()
        draft = ""
        let (previous, roomId, quote) = (sending, roomId, replyTo)
        let card = preview.flatMap { $0.url == LinkPreviews.firstLink(in: text)?.absoluteString ? $0 : nil }
        replyTo = nil
        dropPreview()
        sending = Task {
            await previous?.value
            let sent = if let card {
                await session.send(text, to: roomId, replyTo: quote?.id, preview: card)
            } else if let quote {
                await session.reply(text, to: quote.id, in: roomId)
            } else {
                await session.send(text, to: roomId)
            }
            if !sent, draft.isEmpty {
                draft = text
                replyTo = quote
            }
        }
    }

    /// Leaving the room keeps a draft still waiting for its pause, and stops typing.
    func leave() {
        guard let session else { return }
        if draftSaver != nil && editing == nil {
            draftSaver?.cancel()
            let (text, roomId) = (draft, roomId)
            let quote = replyTo?.id
            Task { await session.setDraft(text, replyTo: quote, in: roomId) }
        }
        session.setTyping(false, in: roomId)
    }

    // MARK: Link previews

    /// Fetches a preview of the draft's first link once typing pauses, when the person allows it.
    private func followLink(in text: String) {
        let link = LinkPreviews.firstLink(in: text)
        guard LinkPreviews.allowed, let link, !refusedPreviews.contains(link.absoluteString) else {
            if link == nil { dropPreview() }
            return
        }
        guard preview?.url != link.absoluteString else { return }
        previewer?.cancel()
        previewer = Task {
            try? await Task.sleep(for: .milliseconds(700))
            guard !Task.isCancelled, let found = await LinkPreviews.fetch(link), !Task.isCancelled else { return }
            preview = found
        }
    }

    /// The person took the preview away; the link stays in the text.
    func removePreview() {
        if let url = preview?.url { refusedPreviews.insert(url) }
        dropPreview()
    }

    private func dropPreview() {
        previewer?.cancel()
        preview = nil
    }

    // MARK: Editing

    func startEditing(_ message: ChatMessage) {
        if editing == nil { keptDraft = draft }
        replyTo = nil
        editing = message
        draft = message.text
    }

    func cancelEditing() {
        guard editing != nil else { return }
        editing = nil
        draft = keptDraft
    }

    /// An edit the relay refused comes back into the composer with its text.
    func restoreRefusedEdit(messageId: String, text: String, message: ChatMessage?) {
        if editing == nil { keptDraft = draft }
        if let message { editing = message }
        draft = text
    }

    private func finishEditing(_ message: ChatMessage, text: String) {
        guard let session else { return }
        editing = nil
        draft = keptDraft
        guard text != message.text else { return }
        Task {
            if await !session.edit(message.id, in: roomId, to: text) { restoreRefusedEdit(messageId: message.id, text: text, message: message) }
        }
    }

    // MARK: Actions

    /// Moves to the message a quote answers, in the room it came from for a private reply; a quote
    /// whose message this device no longer holds, or which was deleted, says so and stays put.
    func jump(to quote: Quote) {
        guard quote.available, !quote.deleted else {
            session?.notice = quote.deleted ? String(localized: "This message was deleted.") : String(localized: "This message is no longer on this device.")
            return
        }
        if let origin = quote.origin {
            session?.show(roomId: origin.roomId, messageId: quote.id)
            return
        }
        Task {
            if await timeline?.jump(to: quote.id) == false {
                session?.notice = String(localized: "This message is no longer on this device.")
            }
        }
    }

    /// Opens a message's actions with what the core allows for it now.
    func open(_ message: ChatMessage, at frame: CGRect) {
        guard selection == nil, message.system == nil else { return }
        Task {
            let allowed = await session?.actions(for: message)
            focused = FocusedMessage(message: message, frame: frame, allowed: allowed)
        }
    }

    func compose(_ kind: ComposeKind) {
        sheet = switch kind {
        case .poll: .poll
        case .event: .event
        case .contact: .shareContact
        }
    }

    func react(_ emoji: String, to message: ChatMessage) {
        focused = nil
        RecentEmoji.record(emoji)
        Task { await session?.react(emoji, to: message) }
    }

    func answer(_ message: ChatMessage) {
        cancelEditing()
        focused = nil
        replyTo = QuoteText.quote(of: message)
        keepReply()
    }

    /// Opens the direct chat with the message's author, its draft answering the message.
    func replyPrivately(_ message: ChatMessage) {
        focused = nil
        Task { await session?.openPrivateReply(message) }
    }

    /// The reply bar closed: the draft no longer answers anything.
    func dropReply() {
        replyTo = nil
        keepReply()
    }

    /// Picking or dropping a reply is kept at once, with the text as it stands.
    private func keepReply() {
        guard let session, editing == nil else { return }
        draftSaver?.cancel()
        let (text, roomId, quote) = (draft, roomId, replyTo?.id)
        Task { await session.setDraft(text, replyTo: quote, in: roomId) }
    }

    func copy(_ messages: [ChatMessage]) {
        Clipboard.copy(MessageCopy.text(of: messages))
        session?.notice = messages.count == 1 ? String(localized: "Copied") : String(localized: "\(messages.count) messages copied")
    }

    func star(_ messages: [ChatMessage]) {
        let starred = !messages.allSatisfy(\.starred)
        Task { await session?.setStarred(starred, messages) }
    }

    /// Leaves the room: its messages stop and this device deletes its keys.
    func leave(_ roomId: String) {
        Task {
            do {
                try await session?.leaveRoom(roomId)
            } catch where ErrorWording.lastAdmin(error) {
                sheet = .chooseAdmin
            } catch {
                session?.notice = ErrorWording.message(for: error)
            }
        }
    }

    func pin(_ message: ChatMessage, for duration: Duration) {
        Task { await session?.pin(message, for: duration) }
    }

    /// Opens the rooms to forward to, unless some messages wait for this device to hold their
    /// attachments: forwarding sends the bytes from here, so the person opens them first.
    func forward(_ messages: [ChatMessage], waiting: [ChatMessage]) {
        guard waiting.isEmpty else {
            session?.notice = ForwardWording.waiting(waiting.count)
            return
        }
        sheet = .forward(messages)
    }

    func forward(_ messages: [ChatMessage], to roomIds: [String]) async -> Bool {
        await session?.forward(messages, to: roomIds) ?? false
    }

    func deleteForEveryone(_ messages: [ChatMessage]) {
        Task {
            for message in messages { await session?.deleteForEveryone(message) }
        }
    }

    /// Hides the messages on the person's devices, with Undo for a few seconds.
    func deleteForMe(_ messages: [ChatMessage]) {
        guard let session else { return }
        Task { await session.deleteForMe(messages) }
        undo = UndoDeletion(messages: messages)
        undoTimer?.cancel()
        undoTimer = Task {
            try? await Task.sleep(for: Self.undoTime)
            guard !Task.isCancelled else { return }
            undo = nil
        }
    }

    func undoDeletion() {
        guard let undo else { return }
        self.undo = nil
        undoTimer?.cancel()
        Task { await session?.undoDeleteForMe(undo.messages) }
    }

    // MARK: Selection

    func startSelecting(_ message: ChatMessage) {
        focused = nil
        selection = [:]
        selectionAllowed = [:]
        toggle(message)
    }

    /// Adds a message to the selection or takes it out; what the core allows for it comes after.
    func toggle(_ message: ChatMessage) {
        guard selection != nil, message.system == nil else { return }
        guard selection?[message.id] == nil else {
            selection?[message.id] = nil
            return
        }
        selection?[message.id] = message
        Task {
            if let allowed = await session?.actions(for: message) { selectionAllowed[message.id] = allowed }
        }
    }

    func endSelecting() {
        selection = nil
        selectionAllowed = [:]
    }

    /// The selected messages a change applies to: those the core allows it for.
    func selected(allowing permitted: (MessageActions) -> Bool) -> [ChatMessage] {
        selected.filter { message in selectionAllowed[message.id].map(permitted) ?? false }
    }

    /// The selected messages, oldest first, as a copy or a forward takes them.
    var selected: [ChatMessage] {
        (selection?.values.map { $0 } ?? []).sorted(by: MessageCopy.chronological)
    }
}

/// A message whose actions are open: where its bubble stands, and what the core allows.
struct FocusedMessage {
    let message: ChatMessage
    let frame: CGRect
    let allowed: MessageActions?
}

/// Messages the person deleted for themselves and can still bring back.
struct UndoDeletion: Equatable {
    let messages: [ChatMessage]
    let id = UUID()

    static func == (lhs: UndoDeletion, rhs: UndoDeletion) -> Bool { lhs.id == rhs.id }
}

/// A question asked before a change to messages.
enum ConversationQuestion: Identifiable {
    case pin(ChatMessage)
    case delete([ChatMessage], everyone: Bool)
    case leave(RoomInfo)

    var id: String {
        switch self {
        case let .leave(room): "leave:\(room.roomId)"
        case let .pin(message): "pin:\(message.id)"
        case let .delete(messages, _): "delete:" + messages.map(\.id).joined(separator: ",")
        }
    }
}

/// What forwarding says when the device does not hold the attachments yet.
enum ForwardWording {
    static func waiting(_ count: Int) -> String {
        count == 1
            ? String(localized: "This device needs the attachment before forwarding it. Open it first, then forward.")
            : String(localized: "This device needs the attachments of \(count) messages before forwarding them. Open them first, then forward.")
    }
}
