#if os(iOS)
import AVFoundation
import SwiftUI
import VisionKit

/// Scan a code: the camera reads a friend's QR code and adds the person of the contact link it holds.
/// Shown only where VisionKit can scan; a device without that, such as the simulator, pastes a link.
struct ScanCodeSection: View {
    @Environment(Session.self) private var session
    let adder: FriendAdder
    @State private var scanning = false
    @State private var error: String?

    /// True on an iPhone whose hardware scans codes, whether or not the camera is allowed yet.
    static var supported: Bool { DataScannerViewController.isSupported }

    var body: some View {
        Section {
            Button(action: start) { RowLabel("Scan a code", systemImage: "qrcode.viewfinder") }
                .rowButton()
                .accessibilityIdentifier("scan-code")
            if let error { ErrorText(error).accessibilityIdentifier("scan-error") }
        } footer: {
            SectionFooter("Point the camera at the code on your friend's screen.")
        }
        .themedRows()
        .sheet(isPresented: $scanning) {
            ScannerSheet { text in
                scanning = false
                Task { await adder.scanned(text, session: session) }
            }
            .themed()
        }
    }

    /// Asks for the camera the first time, then opens the scanner once VisionKit can use it.
    private func start() {
        Task {
            if AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined {
                _ = await AVCaptureDevice.requestAccess(for: .video)
            }
            if DataScannerViewController.isAvailable {
                error = nil
                scanning = true
            } else {
                error = String(localized: "Buccanet can't use the camera. Allow it in Settings, or paste the link below.")
            }
        }
    }
}

/// The camera in a sheet, with Cancel. The first QR code it reads closes it.
private struct ScannerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let found: (String) -> Void

    var body: some View {
        NavigationStack {
            QRScanner(found: found)
                .ignoresSafeArea(edges: .bottom)
                .accessibilityIdentifier("code-scanner")
                .themedTitle("Scan a code")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }.accessibilityIdentifier("cancel-scan")
                    }
                }
        }
    }
}

/// VisionKit's scanner, set to QR codes, handing back the text of the first one it reads.
private struct QRScanner: UIViewControllerRepresentable {
    let found: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.qr])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        if !scanner.isScanning { try? scanner.startScanning() }
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(found: found) }

    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        private let found: (String) -> Void
        private var done = false

        init(found: @escaping (String) -> Void) {
            self.found = found
        }

        func dataScanner(_ scanner: DataScannerViewController, didAdd items: [RecognizedItem], allItems: [RecognizedItem]) {
            for case let .barcode(code) in items {
                guard !done, let text = code.payloadStringValue else { continue }
                done = true
                found(text)
            }
        }
    }
}
#endif
