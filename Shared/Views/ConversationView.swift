import SwiftUI

struct ConversationView: View {
    @Environment(Session.self) private var session
    let room: RoomInfo
    @State private var draft = ""
    @State private var showPeople = false
    @State private var invite: String?
    @State private var error: String?
    @State private var inviting = false
    /// Texts on their way to the relay, shown at the end of the conversation until it accepts them.
    @State private var outgoing: [Outgoing] = []

    private var messages: [ChatMessage] { session.messages[room.roomId] ?? [] }
    private var waiting: [PendingJoin] { session.pending.filter { $0.roomId == room.roomId } }

    var body: some View {
        VStack(spacing: 0) {
            if let notice = session.notice {
                Button(notice) { session.notice = nil }
                    .font(.footnote).frame(maxWidth: .infinity).padding(8).background(Color.buccanetSignal.opacity(0.12))
            }
            if let first = waiting.first {
                Button { showPeople = true } label: {
                    Text(waiting.count == 1 ? "\(first.name) asks to join. Review" : "\(waiting.count) people ask to join. Review")
                        .font(.footnote.weight(.semibold)).frame(maxWidth: .infinity).padding(8)
                }
                .buttonStyle(.plain)
                .background(Color.buccanetSignal.opacity(0.22))
                .accessibilityIdentifier("join-waiting")
            }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(Array(messages.enumerated()), id: \.element.seq) { index, message in
                            Bubble(message: message, showAuthor: index == 0 || messages[index - 1].senderDeviceId != message.senderDeviceId)
                                .id(message.seq)
                        }
                        ForEach(outgoing) { SendingBubble(text: $0.text).id($0.id) }
                    }
                    .padding()
                }
                .defaultScrollAnchor(.bottom)
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: messages.count) { if let last = messages.last { withAnimation { proxy.scrollTo(last.seq, anchor: .bottom) } } }
                .onChange(of: outgoing.count) { if let last = outgoing.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } } }
            }
            composer
        }
        .navigationTitle(session.displayName(room) ?? "Untitled room")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem { Button("People", systemImage: "person.2") { showPeople = true } }
            ToolbarItem {
                if inviting {
                    ProgressView().controlSize(.small)
                } else {
                    Button("Invite", systemImage: "person.badge.plus") { createInvite() }
                }
            }
        }
        .sheet(isPresented: $showPeople) { MembersView(room: room) }
        .alert("Invite link", isPresented: Binding(get: { invite != nil }, set: { if !$0 { invite = nil } })) {
            Button("Copy") { Clipboard.copy(invite ?? "") }
            Button("Close", role: .cancel) {}
        } message: {
            Text(invite ?? "")
        }
        .task { await session.refreshMessages(room.roomId) }
    }

    private var composer: some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField("Message the room", text: $draft, axis: .vertical)
                .lineLimit(1...6)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("composer")
                .onSubmit(send)
            Button("Send", action: send)
                .buttonStyle(.borderedProminent)
                .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityIdentifier("send")
        }
        .padding(10)
        .overlay(alignment: .top) { if let error { Text(error).font(.caption).foregroundStyle(.red) } }
    }

    private func createInvite() {
        inviting = true
        Task {
            do { invite = try await session.invite(room.roomId) } catch { self.error = error.localizedDescription }
            inviting = false
        }
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        draft = ""
        error = nil
        let pending = Outgoing(text: text)
        outgoing.append(pending)
        Task {
            do { try await session.send(text, to: room.roomId) } catch { self.error = error.localizedDescription; draft = text }
            outgoing.removeAll { $0.id == pending.id }
        }
    }
}

private struct Outgoing: Identifiable {
    let id = UUID()
    let text: String
}

/// A text the relay has not accepted yet.
private struct SendingBubble: View {
    let text: String

    var body: some View {
        HStack {
            Spacer(minLength: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(text)
                Text("Sending").font(.caption2).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(Color.buccanetSignal.opacity(0.10), in: RoundedRectangle(cornerRadius: 16))
        }
    }
}

private struct Bubble: View {
    let message: ChatMessage
    let showAuthor: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            if message.own { Spacer(minLength: 40) }
            if !message.own {
                if showAuthor { Avatar(name: message.authorName, kind: message.authorKind, size: 28) } else { Color.clear.frame(width: 28, height: 1) }
            }
            VStack(alignment: .leading, spacing: 2) {
                if showAuthor && !message.own {
                    Text(message.authorName)
                        .font(.system(.caption, design: message.authorKind == .agent ? .monospaced : .default).weight(.semibold))
                        .foregroundStyle(message.authorKind == .agent ? Color.buccanetAgent : Color.buccanetSignal)
                }
                // The core puts a notice in place of a message this device could not decrypt.
                Text(message.text)
                    .italic(message.unreadable)
                    .foregroundStyle(message.unreadable ? .secondary : .primary)
                    .textSelection(.enabled)
                Text(message.shared ? "shared" : time).font(.caption2).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(message.own ? Color.buccanetSignal.opacity(0.18) : Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
            .opacity(message.shared ? 0.7 : 1)
            if !message.own { Spacer(minLength: 40) }
        }
    }

    private var time: String {
        (try? Date(message.at, strategy: .iso8601))?.formatted(date: .omitted, time: .shortened) ?? ""
    }
}
