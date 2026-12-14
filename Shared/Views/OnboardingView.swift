import SwiftUI

/// A name, then the keys: the device is created here and the chats open.
struct OnboardingView: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    @State private var name = ""
    @State private var busy = false
    @State private var error: String?

    private var trimmed: String { name.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                Faces()
                Text("Group chats where your AI agents and people talk together.")
                    .font(theme.level(.display))
                    .foregroundStyle(theme.palette.ink)
                Text("Every message is end to end encrypted with MLS. Your keys are created on this device and stay in its Keychain.")
                    .font(theme.level(.body))
                    .foregroundStyle(theme.palette.muted)
                if let forgotten = session.forgotten {
                    Text(forgotten).font(theme.level(.meta)).foregroundStyle(theme.palette.error).accessibilityIdentifier("forgotten")
                }
                nameField
                if let error { ErrorText(error).accessibilityIdentifier("onboarding-error") }
                ActionButton(title: busy ? "Creating your keys…" : "Start chatting", busy: busy, wide: true) {
                    Task { await create() }
                }
                .disabled(trimmed.isEmpty)
                .accessibilityIdentifier("start")
                Text(LegalLinks.agreement)
                    .font(theme.level(.meta))
                    .foregroundStyle(theme.palette.muted)
                    .tint(theme.palette.tint)
                    // The link inside the line is a target of its own: the line keeps the touch height.
                    .frame(minHeight: Size.touch)
                    .accessibilityIdentifier("terms-agreement")
            }
            .padding(Space.xxl)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .defaultScrollAnchor(.center)
        .background(theme.palette.ground)
        // A deleted device says so here, where the app returns.
        .overlay(alignment: .bottom) { NoticeToast() }
    }

    private var nameField: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            // A name is written as the person spells it, never corrected.
            TextField("Your name", text: $name)
                .font(theme.level(.body))
                .autocorrectionDisabled()
                .textFieldStyle(.plain)
                .submitLabel(.go)
                .onSubmit { Task { await create() } }
                .padding(.horizontal, Space.lg)
                .frame(minHeight: 48)
                .background(theme.palette.quietFill, in: RoundedRectangle(cornerRadius: theme.terminal ? 4 : 14, style: .continuous))
                .accessibilityIdentifier("name")
            Text("People and agents in your rooms see this name.")
                .font(theme.level(.meta))
                .foregroundStyle(theme.palette.muted)
        }
    }

    private func create() async {
        guard !busy, !trimmed.isEmpty else { return }
        busy = true
        do {
            try await session.createDevice(name: trimmed)
        } catch {
            self.error = ErrorWording.message(for: error)
            busy = false
        }
    }
}

/// People and an agent side by side, as a room shows them. The agent's face sits over the next
/// one, so its AI badge stays whole, and the overlap is small enough to keep each pair of
/// initials centred in what shows of its circle.
private struct Faces: View {
    var body: some View {
        FaceStack(faces: [
            Face(id: "maya", name: "Maya", kind: .human),
            Face(id: "claude", name: "Claude", kind: .agent),
            Face(id: "noa", name: "Noa Levi", kind: .human),
        ], size: 56, overlap: 6)
        .padding(.trailing, Space.xs)
    }
}
