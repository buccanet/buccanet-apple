import SwiftUI

/// Reports a person to the Buccanet maintainers: a reason, the person's own words, the messages
/// chosen, and Also block, on by default. The relay receives what this sheet shows and nothing else.
struct ReportSheet: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    let target: ReportTarget
    @State private var reason: ReportReason?
    @State private var details = ""
    @State private var alsoBlock = true
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            GroupedList {
                reasons
                detailsSection
                if !target.messages.isEmpty { quoted }
                if target.personId != nil { blockSection }
                if let error { ErrorText(error).accessibilityIdentifier("report-error").themedRows() }
            }
            .themedList()
            .themedTitle("Report \(target.name)")
            .toolbar { toolbar }
        }
        .interactiveDismissDisabled(busy)
        .macSheet(width: 460, height: 620)
    }

    private var reasons: some View {
        Section {
            ForEach(Reporting.reasons, id: \.title) { choice in
                ReasonRow(title: choice.title, picked: reason == choice.reason) { reason = choice.reason }
            }
        } header: {
            SectionTitle("Reason")
        } footer: {
            SectionFooter("The report goes to the Buccanet maintainers with \(target.name)'s name and devices. \(target.name) gets no notice.")
        }
        .themedRows()
    }

    private var detailsSection: some View {
        Section {
            TextField("What happened (optional)", text: $details, axis: .vertical)
                .lineLimit(3...8)
                .accessibilityIdentifier("report-details")
        } header: {
            SectionTitle("Details")
        }
        .themedRows()
    }

    private var quoted: some View {
        Section {
            ForEach(target.messages, id: \.seq) { message in
                VStack(alignment: .leading, spacing: Space.xs / 2) {
                    Text(message.authorName).font(theme.level(.secondary, .semibold)).foregroundStyle(theme.palette.ink)
                    Text(message.text).font(theme.level(.body)).foregroundStyle(theme.palette.ink)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("report-message")
            }
        } header: {
            SectionTitle(target.messages.count == 1 ? "Message included" : "Messages included")
        } footer: {
            SectionFooter("The maintainers read the text of the messages included. The room's other messages stay end to end encrypted.")
        }
        .themedRows()
    }

    private var blockSection: some View {
        Section {
            Toggle("Also block \(target.name)", isOn: $alsoBlock).accessibilityIdentifier("report-block")
        } footer: {
            SectionFooter("Your devices then delete \(target.name)'s invitations on arrival. You can unblock from Contacts.")
        }
        .themedRows()
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("cancel-report") }
        ToolbarItem(placement: .confirmationAction) {
            if busy {
                ProgressView().controlSize(.small)
            } else {
                Button("Send", action: send).disabled(reason == nil).accessibilityIdentifier("send-report")
            }
        }
    }

    private func send() {
        guard let reason else { return }
        busy = true
        error = nil
        Task {
            do {
                try await session.report(target, reason: reason, details: details, alsoBlock: alsoBlock)
                dismiss()
            } catch {
                self.error = ErrorWording.message(for: error)
                busy = false
            }
        }
    }
}

/// A reason to pick: the whole row picks it, and the mark shows the one picked.
private struct ReasonRow: View {
    @Environment(\.theme) private var theme
    let title: String
    let picked: Bool
    let pick: () -> Void

    var body: some View {
        Button(action: pick) {
            HStack(spacing: Space.md) {
                Text(title).font(theme.level(.body)).foregroundStyle(theme.palette.ink)
                Spacer(minLength: Space.sm)
                SelectionMark(picked: picked)
            }
            .frame(minHeight: 32)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(picked ? .isSelected : [])
        .accessibilityIdentifier("report-reason")
    }
}
