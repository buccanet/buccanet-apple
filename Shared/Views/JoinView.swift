import SwiftUI

/// Joins a room from its invite link, pasted or scanned. As soon as the field holds a link, the room
/// shows as its link describes it: its name, how many are in it, and whether an admin lets each
/// person in. A link that expired or was revoked says so before anyone asks.
struct JoinView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var link = ""
    @State private var preview: RoomPreview?
    @State private var error: String?
    @State private var busy = false
    @State private var scanning = false

    private var trimmed: String { link.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LinkField(title: "Invite link", text: $link, identifier: "invite-link", accepts: Self.isInviteLink)
                    #if os(iOS)
                    if ScanCodeSection.supported {
                        Button { scanning = true } label: { RowLabel("Scan a code", systemImage: "qrcode.viewfinder") }
                            .rowButton()
                            .accessibilityIdentifier("scan-invite")
                    }
                    #endif
                } footer: {
                    if preview == nil { SectionFooter("Paste the link an admin of the room shared, or scan its code.") }
                }
                .themedRows()
                if let preview { RoomPreviewSection(preview: preview) }
                if let error { ErrorText(error).accessibilityIdentifier("join-error").themedRows() }
            }
            .themedList()
            .themedTitle("Join a room")
            .toolbar { toolbar }
            .task(id: trimmed) { await readPreview() }
            #if os(iOS)
            .sheet(isPresented: $scanning) {
                ScannerSheet { text in
                    scanning = false
                    if Self.isInviteLink(text) { link = text } else { error = String(localized: "This code holds no invite link.") }
                }
            }
            #endif
        }
        .macSheet(width: 440, height: 420)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
        ToolbarItem(placement: .confirmationAction) {
            if busy {
                ProgressView().controlSize(.small)
            } else {
                if preview?.joined == true {
                    Button("Open", action: open).accessibilityIdentifier("open-room")
                } else {
                    Button(preview?.approval == false ? "Join" : "Ask to join", action: join)
                        .disabled(preview == nil)
                        .accessibilityIdentifier("join-room")
                }
            }
        }
    }

    /// Reads what the link says of its room once typing pauses; a link the relay no longer
    /// honours shows why at once.
    private func readPreview() async {
        preview = nil
        error = nil
        guard Self.isInviteLink(trimmed) else { return }
        try? await Task.sleep(for: .milliseconds(250))
        guard !Task.isCancelled else { return }
        do {
            preview = try await session.previewInvite(trimmed)
        } catch {
            guard !Task.isCancelled else { return }
            self.error = JoinWording.failure(error)
        }
    }

    /// A room the person is in already opens instead.
    private func open() {
        guard let preview else { return }
        session.selectedRoom = preview.roomId
        dismiss()
    }

    private func join() {
        busy = true
        Task {
            do {
                try await session.join(link: trimmed)
                dismiss()
            } catch {
                self.error = ErrorWording.message(for: error)
                busy = false
            }
        }
    }

    /// The whole link goes to the core: its fragment carries the admins' request keys and the
    /// room's name, which the relay never sees.
    static func isInviteLink(_ text: String) -> Bool {
        text.contains("/join/")
    }
}

/// The room an invite link leads to, before joining it.
private struct RoomPreviewSection: View {
    @Environment(\.theme) private var theme
    let preview: RoomPreview

    var body: some View {
        Section {
            HStack(spacing: Space.md) {
                Avatar(face: Face(id: preview.roomId, name: JoinWording.name(preview), kind: .human), size: Size.avatarRow)
                VStack(alignment: .leading, spacing: Space.xs / 2) {
                    Text(verbatim: JoinWording.name(preview))
                        .font(theme.level(.body, .semibold))
                        .foregroundStyle(theme.palette.ink)
                        .accessibilityIdentifier("preview-title")
                    Text(verbatim: JoinWording.members(preview.memberCount))
                        .font(theme.level(.secondary))
                        .foregroundStyle(theme.palette.muted)
                        .accessibilityIdentifier("preview-members")
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(JoinWording.name(preview)), \(JoinWording.members(preview.memberCount))")
            .accessibilityIdentifier("join-preview")
        } footer: {
            SectionFooter(JoinWording.admission(preview))
        }
        .themedRows()
    }
}

/// What the preview says of a room.
enum JoinWording {
    static func name(_ preview: RoomPreview) -> String {
        let title = preview.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return title.isEmpty ? String(localized: "A room") : title
    }

    static func members(_ count: UInt32) -> String {
        count == 1 ? String(localized: "1 member") : String(localized: "\(count) members")
    }

    /// A link the relay does not know, never issued or revoked, reads like an expired one: either
    /// way the person needs a new link from an admin.
    static func failure(_ error: Error) -> String {
        if case let BuccanetError.Failed(_, code) = error, code == "not_found" { return ErrorWording.inviteExpired }
        return ErrorWording.message(for: error)
    }

    static func admission(_ preview: RoomPreview) -> LocalizedStringResource {
        if preview.joined { return "You're already in this room." }
        return preview.approval
            ? "An admin of the room lets you in. The room appears in your list as soon as they do."
            : "You join at once."
    }
}
