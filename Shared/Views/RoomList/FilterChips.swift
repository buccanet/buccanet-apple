import SwiftUI

/// The chips under the search field: All, Unread, Groups and each of the person's lists, then a
/// chip that makes a list. A list chip's menu renames or deletes it. The chosen chip is filled.
struct FilterChips: View {
    @Environment(Session.self) private var session
    @Binding var filter: RoomFilter
    let naming: (ListNaming) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Space.sm) {
                Chip(title: String(localized: "All"), picked: filter == .all) { filter = .all }
                    .accessibilityIdentifier("filter-all")
                Chip(title: String(localized: "Unread"), picked: filter == .unread) { filter = .unread }
                    .accessibilityIdentifier("filter-unread")
                Chip(title: String(localized: "Groups"), picked: filter == .groups) { filter = .groups }
                    .accessibilityIdentifier("filter-groups")
                ForEach(session.lists, id: \.id) { list in
                    Chip(title: list.name, picked: filter == .list(list.id)) { filter = .list(list.id) }
                        .contextMenu { listMenu(list) }
                        .accessibilityIdentifier("filter-list")
                }
                Button { naming(.create(room: nil)) } label: {
                    Image(systemName: "plus")
                        .font(theme.level(.secondary, .semibold))
                        .frame(minWidth: Size.touch / 1.5, minHeight: Size.touch / 1.5)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .foregroundStyle(theme.palette.muted)
                .accessibilityLabel("New list")
                .accessibilityIdentifier("new-list")
            }
            .padding(.vertical, Space.xs)
        }
        .animation(Motion.micro, value: filter)
    }

    @Environment(\.theme) private var theme

    @ViewBuilder
    private func listMenu(_ list: ChatList) -> some View {
        Button("Rename", systemImage: "pencil") { naming(.rename(list)) }
        Button("Delete list", systemImage: "trash", role: .destructive) {
            if filter == .list(list.id) { filter = .all }
            Task { await session.deleteList(list) }
        }
    }
}

/// One chip: a soft capsule, filled with the action colour once chosen; Terminal brackets it.
private struct Chip: View {
    @Environment(\.theme) private var theme
    let title: String
    let picked: Bool
    let pick: () -> Void

    var body: some View {
        let palette = theme.palette
        Button(action: pick) {
            Text(verbatim: theme.terminal ? (picked ? "[\(title.lowercased())]" : title.lowercased()) : title)
                .font(theme.level(.secondary, picked ? .semibold : nil))
                .foregroundStyle(picked ? (theme.terminal ? palette.action : palette.onAction) : palette.ink)
                .padding(.horizontal, Space.md)
                .padding(.vertical, Space.xs + 2)
                .background(theme.terminal ? Color.clear : (picked ? palette.action : palette.quietFill), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(picked ? [.isSelected] : [])
    }
}

/// A list the person names: a new one, for a room or for the chips, or one renamed.
enum ListNaming: Identifiable {
    case create(room: RoomInfo?)
    case rename(ChatList)

    var id: String {
        switch self {
        case let .create(room): "create:\(room?.roomId ?? "")"
        case let .rename(list): "rename:\(list.id)"
        }
    }
}

/// The sheet that names a list.
struct ListNameSheet: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    let naming: ListNaming
    @State private var name = ""
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Work, Family, Clients", text: $name)
                        .focused($focused)
                        .onSubmit(save)
                        .accessibilityIdentifier("list-name")
                } footer: {
                    SectionFooter("A room can be in several lists, and every device of yours shows them.")
                }
                .themedRows()
            }
            .themedList()
            .themedTitle(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(blank).accessibilityIdentifier("save-list")
                }
            }
        }
        .onAppear {
            if case let .rename(list) = naming { name = list.name }
            focused = true
        }
        .macSheet(width: 400, height: 220)
    }

    private var title: LocalizedStringResource {
        if case .rename = naming { return "Rename list" }
        return "New list"
    }

    private var blank: Bool { name.trimmingCharacters(in: .whitespaces).isEmpty }

    private func save() {
        guard !blank else { return }
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        Task {
            switch naming {
            case let .create(room): await session.createList(trimmed, with: room)
            case let .rename(list): await session.renameList(list, to: trimmed)
            }
        }
        dismiss()
    }
}
