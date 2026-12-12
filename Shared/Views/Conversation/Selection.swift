import SwiftUI

/// The header while messages are selected: how many, and Cancel.
struct SelectionHeader: ToolbarContent {
    @Environment(ConversationController.self) private var controller

    var body: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            Text("\(controller.selection?.count ?? 0) selected")
                .font(.headline)
                .accessibilityIdentifier("selection-count")
        }
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel", action: controller.endSelecting)
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("selection-cancel")
        }
    }
}

/// The actions on the messages selected, in place of the composer: Copy, Forward, Star and
/// Delete, each acting only on the messages that allow it and greyed when none does.
struct SelectionBar: View {
    @Environment(ConversationController.self) private var controller
    @Environment(\.theme) private var theme

    var body: some View {
        let copied = controller.selected(allowing: \.copy)
        let forwarded = controller.selected(allowing: \.forward)
        let waiting = controller.selected(allowing: \.forwardNeedsDownload)
        let starred = controller.selected.filter { !$0.deleted && $0.seq > 0 }
        let deleted = controller.selected.filter { $0.seq > 0 }
        HStack(spacing: 0) {
            action("Copy", "doc.on.doc", "selection-copy", enabled: !copied.isEmpty) {
                controller.copy(copied)
                controller.endSelecting()
            }
            action("Forward", "arrowshape.turn.up.right", "selection-forward", enabled: !forwarded.isEmpty || !waiting.isEmpty) {
                controller.forward(forwarded, waiting: waiting)
            }
            action(starred.allSatisfy(\.starred) && !starred.isEmpty ? "Unstar" : "Star", "star", "selection-star", enabled: !starred.isEmpty) {
                controller.star(starred)
                controller.endSelecting()
            }
            action("Delete", "trash", "selection-delete", enabled: !deleted.isEmpty) {
                let everyone = controller.selected(allowing: \.deleteForEveryone).count == deleted.count
                controller.question = .delete(deleted, everyone: everyone)
            }
        }
        .padding(.vertical, Space.sm)
        .background(theme.palette.ground)
        .overlay(alignment: .top) { Rectangle().fill(theme.palette.separator).frame(height: 1) }
    }

    private func action(_ title: LocalizedStringKey, _ symbol: String, _ id: String, enabled: Bool, run: @escaping () -> Void) -> some View {
        Button(action: run) {
            VStack(spacing: Space.xs) {
                Image(systemName: symbol).font(theme.level(.heading))
                Text(title).font(theme.level(.small))
            }
            .frame(maxWidth: .infinity, minHeight: Size.touch)
            .foregroundStyle(enabled ? theme.palette.tint : theme.palette.muted)
            // A plain button takes clicks only where it draws; the whole cell answers, gaps included.
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityIdentifier(id)
    }
}
