import SwiftUI

struct ConversationView: View {
    @Environment(Session.self) private var session
    let room: RoomInfo
    @State private var draft = ""
    @State private var showPeople = false
    @State private var invite: String?
    @State private var error: String?

    private var messages: [ChatMessage] { session.messages[room.roomId] ?? [] }

    var body: some View {
        VStack(spacing: 0) {
            if let notice = session.notice {
                Button(notice) { session.notice = nil }
                    .font(.footnote).frame(maxWidth: .infinity).padding(8).background(Color.buccanetSignal.opacity(0.12))
            }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(Array(messages.enumerated()), id: \.element.seq) { index, message in
                            Bubble(message: message, showAuthor: index == 0 || messages[index - 1].senderDeviceId != message.senderDeviceId)
                                .id(message.seq)
                        }
                    }
                    .padding()
                }
                .onChange(of: messages.count) { if let last = messages.last { proxy.scrollTo(last.seq, anchor: .bottom) } }
            }
            composer
        }
        .navigationTitle(room.title ?? "Untitled room")
        .toolbar {
            ToolbarItem { Button("People", systemImage: "person.2") { showPeople = true } }
            ToolbarItem { Button("Invite", systemImage: "person.badge.plus") { Task { invite = try? await session.invite(room.roomId) } } }
        }
        .sheet(isPresented: $showPeople) { MembersView(room: room) }
        .alert("Invite link", isPresented: Binding(get: { invite != nil }, set: { if !$0 { invite = nil } })) {
            Button("Copy") { copy(invite ?? "") }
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

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        draft = ""
        Task {
            do { try await session.send(text, to: room.roomId) } catch { self.error = error.localizedDescription; draft = text }
        }
    }

    private func copy(_ text: String) {
        #if os(iOS)
        UIPasteboard.general.string = text
        #else
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #endif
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
