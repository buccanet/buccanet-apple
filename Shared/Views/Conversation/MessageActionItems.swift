import SwiftUI

/// One action of a message's menu.
struct MessageActionItem: Identifiable {
    let id: String
    let title: String
    let symbol: String
    var destructive = false
    let run: () -> Void

    /// The key that runs the action while a message's actions are open, shown in the Mac menu too.
    var key: KeyEquivalent? {
        switch id {
        case "reply": "r"
        case "copy": "c"
        case "forward": "f"
        case "star": "s"
        case "pin": "p"
        case "edit": "e"
        case "info": "i"
        case "select": "x"
        case "delete": .delete
        default: nil
        }
    }
}

/// The actions a message offers, in the order every platform shows them: Reply, Reply privately, Copy, Forward,
/// Star, Pin, Edit, Info, Select, Delete, then Report for someone else's. Each appears only when
/// the core allows it now, as `message_actions` says.
@MainActor
enum MessageActionItems {
    static func items(
        for message: ChatMessage, allowed: MessageActions?, controller: ConversationController, report: ReportTarget?,
        commands: MessageCommands
    ) -> [MessageActionItem] {
        let allowed = allowed ?? MessageActions(
            reply: false, copy: !message.deleted, react: false, forward: false, forwardNeedsDownload: false,
            edit: false, deleteForEveryone: false, pin: false, replyPrivately: false
        )
        let close = { controller.focused = nil }
        var items: [MessageActionItem] = []
        if allowed.reply {
            items.append(MessageActionItem(id: "reply", title: String(localized: "Reply"), symbol: "arrowshape.turn.up.left") { controller.answer(message) })
        }
        if allowed.replyPrivately {
            items.append(MessageActionItem(id: "reply-privately", title: String(localized: "Reply privately"), symbol: "person.bubble") {
                controller.replyPrivately(message)
            })
        }
        if allowed.copy {
            items.append(MessageActionItem(id: "copy", title: String(localized: "Copy"), symbol: "doc.on.doc") { close(); controller.copy([message]) })
        }
        if allowed.forward || allowed.forwardNeedsDownload {
            items.append(MessageActionItem(id: "forward", title: String(localized: "Forward"), symbol: "arrowshape.turn.up.right") {
                close()
                controller.forward([message], waiting: allowed.forwardNeedsDownload ? [message] : [])
            })
        }
        if message.seq > 0 && !message.deleted {
            let title = message.starred ? String(localized: "Unstar") : String(localized: "Star")
            items.append(MessageActionItem(id: "star", title: title, symbol: message.starred ? "star.slash" : "star") { close(); controller.star([message]) })
        }
        if allowed.pin {
            let title = message.pinned ? String(localized: "Unpin") : String(localized: "Pin")
            items.append(MessageActionItem(id: "pin", title: title, symbol: message.pinned ? "pin.slash" : "pin") {
                close()
                if message.pinned { controller.pin(message, for: .zero) } else { controller.question = .pin(message) }
            })
        }
        if allowed.edit {
            items.append(MessageActionItem(id: "edit", title: String(localized: "Edit"), symbol: "pencil") {
                close()
                // A poll's question has its own sheet; the options and answers stay as they are.
                if message.poll != nil { controller.sheet = .editPoll(message) } else { controller.startEditing(message) }
            })
        }
        items += later(message, allowed: allowed, controller: controller, report: report, commands: commands)
        return items
    }

    /// Info, Select, Select text on the iPhone, Retry and Discard, Delete, Report.
    private static func later(
        _ message: ChatMessage, allowed: MessageActions, controller: ConversationController, report: ReportTarget?, commands: MessageCommands
    ) -> [MessageActionItem] {
        let close = { controller.focused = nil }
        var items: [MessageActionItem] = []
        if message.own && message.seq > 0 && !message.deleted {
            items.append(MessageActionItem(id: "info", title: String(localized: "Info"), symbol: "info.circle") { close(); controller.sheet = .info(message) })
        }
        if message.seq > 0 {
            items.append(MessageActionItem(id: "select", title: String(localized: "Select"), symbol: "checkmark.circle") { controller.startSelecting(message) })
        }
        if !message.text.isEmpty && !message.deleted {
            items.append(MessageActionItem(id: "select-text", title: String(localized: "Select text"), symbol: "selection.pin.in.out") { close(); controller.sheet = .selectText(message) })
        }
        if message.delivery == .failed {
            items.append(MessageActionItem(id: "retry", title: String(localized: "Retry"), symbol: "arrow.clockwise") { close(); commands.retry(message) })
            items.append(MessageActionItem(id: "discard", title: String(localized: "Discard"), symbol: "trash", destructive: true) { close(); commands.discard(message) })
        }
        if message.seq > 0 {
            items.append(MessageActionItem(id: "delete", title: String(localized: "Delete"), symbol: "trash", destructive: true) {
                close()
                controller.question = .delete([message], everyone: allowed.deleteForEveryone)
            })
        }
        if let report {
            items.append(MessageActionItem(id: "report", title: String(localized: "Report message"), symbol: "exclamationmark.bubble", destructive: true) { close(); commands.report(report) })
        }
        return items
    }
}
