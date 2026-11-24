import Foundation
import Observation

/// One Buccanet device for the app: owns the Rust client, mirrors its state for SwiftUI,
/// and persists every change in the Keychain.
@MainActor
@Observable
final class Session {
    enum Status: Equatable {
        case loading
        case needsDevice
        case ready
        case failed(String)
    }

    var status: Status = .loading
    var me: (deviceId: String, name: String)?
    var rooms: [RoomInfo] = []
    var messages: [String: [ChatMessage]] = [:]
    var pending: [PendingJoin] = []
    var live = false
    var notice: String?
    /// A sheet asked for from outside the view tree, such as the Mac menu bar.
    var request: SheetRequest?

    enum SheetRequest {
        case newRoom
        case join
    }

    private var client: BuccanetClient?
    private var follower: Task<Void, Never>?

    /// Set per build configuration in project.yml: the local relay in Debug, production in Release.
    var relayURL: String {
        guard let url = Bundle.main.object(forInfoDictionaryKey: "BuccanetRelayURL") as? String, !url.isEmpty else {
            preconditionFailure("BuccanetRelayURL is missing from Info.plist; project.yml sets it per configuration.")
        }
        return url
    }

    func boot() async {
        guard let stored = Keychain.load() else {
            status = .needsDevice
            return
        }
        do {
            await begin(try BuccanetClient.restore(state: stored, host: Host(session: self)))
        } catch {
            status = .failed(error.localizedDescription)
        }
    }

    /// Registers the device; a registration failure stays with the caller, the onboarding view.
    func createDevice(name: String) async throws {
        await begin(try await BuccanetClient.register(relayUrl: relayURL, name: name, kind: .human, host: Host(session: self)))
    }

    /// The onboarding view is gone once the status is ready, so a startup failure after that
    /// becomes the session's failed state instead of an error nobody sees.
    private func begin(_ client: BuccanetClient) async {
        do {
            try await start(client)
        } catch {
            status = .failed(error.localizedDescription)
        }
    }

    private func start(_ client: BuccanetClient) async throws {
        self.client = client
        me = (client.deviceId(), client.name())
        status = .ready
        try await client.sync()
        await refreshRooms()
        for room in rooms {
            await refreshMessages(room.roomId)
            if room.admin {
                pending += (try? await client.pendingRequests(roomId: room.roomId)) ?? []
            }
        }
        follower = Task.detached { await client.run() }
    }

    func refreshRooms() async {
        guard let client else { return }
        rooms = await client.rooms().sorted { $0.lastSeq > $1.lastSeq }
    }

    func refreshMessages(_ roomId: String) async {
        guard let client else { return }
        messages[roomId] = (try? await client.messages(roomId: roomId, afterSeq: 0)) ?? []
    }

    func send(_ text: String, to roomId: String) async throws {
        guard let client else { return }
        _ = try await client.sendText(roomId: roomId, text: text)
        await refreshMessages(roomId)
    }

    func createRoom(title: String, approval: Bool, maxMembers: UInt32) async throws -> RoomInfo? {
        guard let client else { return nil }
        var policy = defaultRoomPolicy()
        policy.approval = approval
        policy.maxMembers = maxMembers
        let room = try await client.createRoom(title: title.isEmpty ? nil : title, policy: policy)
        await refreshRooms()
        return room
    }

    func invite(_ roomId: String) async throws -> String {
        guard let client else { return "" }
        return try await client.createInvite(roomId: roomId)
    }

    func join(link: String) async throws {
        guard let client else { return }
        _ = try await client.join(link: link)
        notice = "Join requested. The room appears once an admin lets you in."
    }

    func decide(_ request: PendingJoin, approve: Bool) async throws {
        guard let client else { return }
        if approve {
            try await client.approve(roomId: request.roomId, requestId: request.requestId)
        } else {
            try await client.reject(roomId: request.roomId, requestId: request.requestId)
        }
        pending.removeAll { $0.requestId == request.requestId }
        await refreshRooms()
    }

    fileprivate func saveFailed(_ error: Error) {
        notice = "\(error.localizedDescription) Recent changes may be lost when the app restarts."
    }

    fileprivate func apply(_ event: ClientEvent) async {
        switch event {
        case let .message(message):
            var list = messages[message.roomId] ?? []
            if !list.contains(where: { $0.seq == message.seq }) {
                list.append(message)
                messages[message.roomId] = list.sorted { $0.seq < $1.seq }
            }
            await refreshRooms()
        case let .joinRequested(request):
            pending.removeAll { $0.requestId == request.requestId }
            pending.append(request)
        case .joinedRoom, .roomUpdated, .leftRoom:
            await refreshRooms()
        case let .historyImported(roomId, count, sharedBy):
            await refreshMessages(roomId)
            notice = "\(sharedBy) shared \(count) earlier \(count == 1 ? "message" : "messages")."
        case .joinRejected:
            notice = "Your request to join was declined."
        case let .connection(isLive):
            live = isLive
        case .error:
            break
        }
    }
}

/// Bridges the SDK callbacks, which arrive on Rust threads, to the main actor.
private final class Host: BuccanetHost, @unchecked Sendable {
    private weak var session: Session?

    init(session: Session) {
        self.session = session
    }

    func onEvent(event: ClientEvent) {
        Task { @MainActor [weak session] in await session?.apply(event) }
    }

    func saveState(state: Data) {
        do {
            try Keychain.save(state)
        } catch {
            Task { @MainActor [weak session] in session?.saveFailed(error) }
        }
    }
}
