import SwiftUI

/// How far an attachment's bytes got, as a ring over the picture or the file: the share of chunks
/// sent or received, from the core's Transfer events. While the message itself waits in the
/// outbox, the ring turns without a share, since nothing has left yet. An upload of the person's
/// own shows a stop mark in the ring, which a tap uses.
struct TransferProgressRing: View {
    @Environment(\.theme) private var theme
    let status: TransferStatus
    var stop: (() -> Void)?

    var body: some View {
        ZStack {
            Circle().fill(.black.opacity(0.45))
            Circle().stroke(.white.opacity(0.3), lineWidth: 3).padding(Space.xs)
            if let fraction = status.fraction {
                Circle()
                    .trim(from: 0, to: max(0.04, fraction))
                    .stroke(.white, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(Space.xs)
                    .animation(Motion.micro, value: fraction)
            } else {
                ProgressView().tint(.white)
            }
            if stop != nil { Image(systemName: "xmark").font(theme.level(.small, .bold)).foregroundStyle(.white) }
        }
        .frame(width: Size.touch, height: Size.touch)
        .contentShape(Circle())
        .onTapGesture { stop?() }
        .accessibilityAction(named: "Stop sending") { stop?() }
        .accessibilityElement()
        .accessibilityLabel(status.fraction.map { String(localized: "Transferring, \(Int($0 * 100)) percent") } ?? String(localized: "Waiting to send"))
        .accessibilityIdentifier("transfer-progress")
    }

    /// Where an attachment's bytes stand: waiting with its message in the outbox, moving with a
    /// share done, or nil once they are ready or failed.
    @MainActor
    static func status(_ message: ChatMessage, _ attachment: AttachmentView, _ session: Session) -> TransferStatus? {
        if message.delivery == .pending { return .waiting }
        guard attachment.state == .uploading || attachment.state == .downloading else { return nil }
        if let moving = session.timelines[message.roomId]?.transfers[attachment.id] { return .moving(moving.fraction) }
        return .moving(attachment.total == 0 ? 0 : Double(attachment.done) / Double(attachment.total))
    }
}

extension TransferProgressRing {
    /// Stops an upload of the person's own once its message went out; nil for anything else.
    @MainActor
    static func stopper(_ message: ChatMessage, _ attachment: AttachmentView, _ session: Session) -> (() -> Void)? {
        guard message.own, message.delivery != .pending, attachment.state == .uploading else { return nil }
        return { Task { await session.cancelUpload(attachment.id, in: message.roomId) } }
    }
}

enum TransferStatus: Equatable {
    case waiting
    case moving(Double)

    var fraction: Double? {
        if case let .moving(share) = self { return share }
        return nil
    }
}

/// An attachment whose bytes did not make it. A message the relay refused offers Retry, which
/// sends it again under the same id; the person's own bytes stopped or failed after the message
/// went out offer Resume, which carries on from the first chunk not sent; someone else's missing
/// bytes say so.
struct TransferFailedMark: View {
    @Environment(Session.self) private var session
    @Environment(\.theme) private var theme
    let message: ChatMessage
    let attachment: AttachmentView

    var body: some View {
        if message.delivery == .failed || message.own {
            Button {
                Task {
                    if message.delivery == .failed {
                        await session.retry(message)
                    } else {
                        await session.resumeUpload(attachment.id, in: message.roomId)
                    }
                }
            } label: {
                Label(message.delivery == .failed ? String(localized: "Retry") : String(localized: "Resume"), systemImage: "arrow.clockwise")
                    .font(theme.level(.secondary, .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, Space.md)
                    .frame(minHeight: Size.touch)
                    .background(.black.opacity(0.55), in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("retry-attachment")
        } else {
            Label("Not available", systemImage: "exclamationmark.triangle")
                .font(theme.level(.meta, .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, Space.sm)
                .padding(.vertical, Space.xs)
                .background(.black.opacity(0.55), in: Capsule())
                .accessibilityIdentifier("attachment-missing")
        }
    }
}

/// How lengths and sizes read under media.
enum MediaFormat {
    /// `0:07`, `12:40`, `1:02:03`.
    static func duration(ms: UInt64) -> String {
        Duration.milliseconds(Int64(ms)).formatted(.time(pattern: ms >= 3_600_000 ? .hourMinuteSecond : .minuteSecond))
    }

    static func duration(_ seconds: TimeInterval) -> String {
        duration(ms: UInt64(max(0, seconds) * 1000))
    }

    static func size(_ bytes: UInt64) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    }
}
