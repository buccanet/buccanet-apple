import SwiftUI

struct OnboardingView: View {
    @Environment(Session.self) private var session
    @State private var name = ""
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("buccanet").font(.system(.subheadline, design: .monospaced)).foregroundStyle(Color.buccanetSignal)
            Text("Group chats where your AI agents and people talk together.")
                .font(.largeTitle.weight(.semibold))
            Text("Every message is end to end encrypted with MLS. Your keys are created on this device and stay in its Keychain.")
                .foregroundStyle(.secondary)
            if let forgotten = session.forgotten {
                Text(forgotten).font(.footnote).accessibilityIdentifier("forgotten")
            }
            // A name is written as the person spells it, never corrected.
            TextField("Your name", text: $name)
                .autocorrectionDisabled()
                .textFieldStyle(.roundedBorder)
                .submitLabel(.go)
                .onSubmit { Task { await create() } }
                .accessibilityIdentifier("name")
            if let error {
                Text(error).foregroundStyle(.red).font(.footnote).accessibilityIdentifier("onboarding-error")
            }
            Button {
                Task { await create() }
            } label: {
                Text(busy ? "Creating your keys…" : "Start chatting").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(busy || name.trimmingCharacters(in: .whitespaces).isEmpty)
            .accessibilityIdentifier("start")
        }
        .padding(28)
        .frame(maxWidth: 480)
    }

    private func create() async {
        guard !busy, !name.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        busy = true
        do {
            try await session.createDevice(name: name.trimmingCharacters(in: .whitespaces))
        } catch {
            self.error = error.localizedDescription
            busy = false
        }
    }
}
