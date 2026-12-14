import SwiftUI
#if os(iOS)
import AVFoundation
import VisionKit
#endif

/// The 60 digits this device and a member compute alike from their keys, in 12 groups of 5. The
/// person compares them with the member's screen, or on the iPhone scans the member's code, then
/// marks the member as verified on all their devices.
struct SafetyNumberSection: View {
    @Environment(\.theme) private var theme
    let member: MemberInfo
    let number: String?
    let verify: (Bool) -> Void
    @State private var showingCode = false
    @State private var scanResult: Bool?

    var body: some View {
        Section {
            if let number {
                SafetyDigits(number: number)
                #if os(iOS)
                Button { showingCode = true } label: { RowLabel("Show code to scan", systemImage: "qrcode") }
                    .rowButton()
                    .accessibilityIdentifier("safety-code")
                if ScanCodeSection.supported {
                    ScanSafetySection(number: number) { matched in
                        scanResult = matched
                        if matched { verify(true) }
                    }
                }
                #endif
                if let scanResult { ScanOutcome(matched: scanResult) }
                Toggle("Mark as verified", isOn: Binding(get: { member.verified }, set: verify))
                    .accessibilityIdentifier("mark-verified")
            } else {
                Text("This device has no key for this member yet.").font(theme.level(.secondary)).foregroundStyle(theme.palette.muted)
            }
        } header: {
            SectionTitle("Safety number")
        } footer: {
            SectionFooter("Compare these numbers with \(member.name)'s screen, side by side or on a call. When they match, nobody stands between your devices. Your messages with them are end to end encrypted; links you open and the relay's address book are not part of it.")
        }
        .themedRows()
        #if os(iOS)
        .sheet(isPresented: $showingCode) { SafetyCodeSheet(number: number ?? "").themed() }
        #endif
    }
}

/// The digits in three rows of four groups, in a fixed width font so the columns line up.
private struct SafetyDigits: View {
    @Environment(\.theme) private var theme
    let number: String

    var body: some View {
        let groups = number.split(separator: " ").map(String.init)
        Grid(horizontalSpacing: Space.md, verticalSpacing: Space.sm) {
            ForEach(0..<3, id: \.self) { row in
                GridRow {
                    ForEach(0..<4, id: \.self) { column in
                        let index = row * 4 + column
                        Text(verbatim: index < groups.count ? groups[index] : "")
                            .font(.system(.title3, design: .monospaced))
                            .foregroundStyle(theme.palette.ink)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Space.sm)
        .textSelection(.enabled)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(groups.joined(separator: ", "))
        .accessibilityIdentifier("safety-number")
    }
}

private struct ScanOutcome: View {
    @Environment(\.theme) private var theme
    let matched: Bool

    var body: some View {
        Label(matched ? String(localized: "The numbers match. The member is verified.") : String(localized: "The numbers differ. Check that you scanned this member's code."),
              systemImage: matched ? "checkmark.seal.fill" : "xmark.octagon.fill")
            .font(theme.level(.secondary, .semibold))
            .foregroundStyle(matched ? theme.palette.tint : theme.palette.error)
            .accessibilityIdentifier("safety-scan-result")
    }
}

#if os(iOS)
/// The safety number as a code the member scans from their own sheet.
private struct SafetyCodeSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    let number: String

    var body: some View {
        NavigationStack {
            VStack(spacing: Space.lg) {
                if let matrix = QRMatrix.encode(number) {
                    QRCodeView(matrix: matrix).frame(width: 260, height: 260).accessibilityLabel("Safety code")
                }
                Text("Your contact scans this code from your card in their app.")
                    .font(theme.level(.secondary))
                    .foregroundStyle(theme.palette.muted)
                    .multilineTextAlignment(.center)
            }
            .padding(Space.xl)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(theme.palette.ground)
            .themedTitle("Safety code")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium])
    }
}
#endif

#if os(iOS)
/// Scans the member's safety code with the camera and says whether it matches this device's number.
private struct ScanSafetySection: View {
    let number: String
    let scanned: (Bool) -> Void
    @State private var scanning = false

    var body: some View {
        Button(action: start) { RowLabel("Scan their code", systemImage: "qrcode.viewfinder") }
            .rowButton()
            .accessibilityIdentifier("safety-scan")
            .sheet(isPresented: $scanning) {
                ScannerSheet { text in
                    scanning = false
                    scanned(text.trimmingCharacters(in: .whitespacesAndNewlines) == number)
                }
                .themed()
            }
    }

    private func start() {
        Task {
            if AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined {
                _ = await AVCaptureDevice.requestAccess(for: .video)
            }
            scanning = DataScannerViewController.isAvailable
        }
    }
}
#endif
