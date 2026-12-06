import Foundation
import Observation
import os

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
    /// The id of this device's profile photo, which the person's other devices share.
    var myPhoto: String?
    let photos = PhotoStore()
    var rooms: [RoomInfo] = []
    var messages: [String: [ChatMessage]] = [:]
    var pending: [PendingJoin] = []
    /// The person's contacts, the persons it blocked, its devices, and the invitations waiting for an answer.
    var contacts: [Contact] = []
    var blocked: [Contact] = []
    var devices: [DeviceInfo] = []
    var invitations: [Invitation] = []
    /// Presence, typing and read positions of each room's members, by room.
    var activity: [String: [Activity]] = [:]
    /// The room the list shows, set from outside the list when Message opens a direct chat.
    var selectedRoom: String?
    var live = false
    /// True while a window of the app is in front; a message for the room on screen then needs no alert.
    var active = true
    var notice: String?
    /// Why onboarding shows again, when the relay forgot the device this app held.
    var forgotten: String?
    /// A sheet asked for from outside the view tree, such as the Mac menu bar.
    var request: SheetRequest?
    /// Join requests whose card the person put away in their room; each stays in People and in the
    /// room list until it is answered, and the cards come back on the next launch.
    var hiddenJoinCards: Set<String> = []

    enum SheetRequest {
        case newRoom
        case join
        case contacts
        case devices
        case profile
    }

    private(set) var client: BuccanetClient?
    private var host: Host?
    private var follower: Task<Void, Never>?
    @ObservationIgnored private(set) var alerts: Alerts?

    /// Set per build configuration in project.yml: the local relay in Debug, production in Release.
    var relayURL: String {
        guard let url = Bundle.main.object(forInfoDictionaryKey: "BuccanetRelayURL") as? String, !url.isEmpty else {
            preconditionFailure("BuccanetRelayURL is missing from Info.plist; project.yml sets it per configuration.")
        }
        return url
    }

    func boot() async {
        status = .loading
        Keychain.prepareForTests()
        guard let stored = Keychain.load() else {
            status = .needsDevice
            return
        }
        do {
            await begin(try BuccanetClient.restore(state: stored, host: newHost()))
        } catch {
            status = .failed(ErrorWording.message(for: error))
        }
    }

    /// Registers the device; a registration failure stays with the caller, the onboarding view.
    func createDevice(name: String) async throws {
        await begin(try await BuccanetClient.register(relayUrl: relayURL, name: name, kind: .human, host: newHost()))
    }

    private func newHost() -> Host {
        let host = Host(session: self)
        self.host = host
        return host
    }

    /// The onboarding view is gone once the status is ready, so a startup failure after that
    /// becomes the session's failed state instead of an error nobody sees.
    private func begin(_ client: BuccanetClient) async {
        do {
            try await start(client)
        } catch let BuccanetError.Failed(_, code) where code == Self.deviceUnknown {
            forget()
        } catch {
            status = .failed(ErrorWording.message(for: error))
        }
    }

    /// The relay's code for a device it no longer knows, such as one a fresh relay never saw.
    private static let deviceUnknown = "device_unknown"

    /// Only the relay's device_unknown means the device is gone: its blob moves to an archive in
    /// the Keychain, no later save writes it back, and onboarding offers a new device.
    private func forget() {
        close()
        do {
            try Keychain.archive()
            forgotten = "The relay no longer knows this device. Its keys are set aside in the Keychain, and you can create a new device."
        } catch {
            forgotten = "The relay no longer knows this device, and its keys could not be set aside in the Keychain."
        }
        status = .needsDevice
    }

    /// Deletes this device: the core leaves every room, leaves the person or deletes its mailbox,
    /// and has the relay delete the device. The app then stops following, erases its Keychain items
    /// and shows onboarding. A failure leaves the device as it was, and the call can be made again.
    func deleteThisDevice() async throws {
        guard let client else { return }
        try await client.deleteThisDevice()
        close()
        forgotten = nil
        status = .needsDevice
        do {
            try Keychain.eraseAll()
            notice = "This device is deleted."
        } catch {
            notice = "This device is deleted, and the Keychain kept its keys: \(error.localizedDescription)"
        }
    }

    /// Stops the client and forgets what the screens show; no later save reaches the Keychain.
    private func close() {
        host?.retire()
        follower?.cancel()
        client = nil
        me = nil
        myPhoto = nil
        photos.reset()
        hiddenJoinCards = []
        rooms = []
        messages = [:]
        pending = []
        activity = [:]
        contacts = []
        blocked = []
        devices = []
        invitations = []
        selectedRoom = nil
    }

    private func start(_ client: BuccanetClient) async throws {
        self.client = client
        me = (client.deviceId(), client.name())
        forgotten = nil
        status = .ready
        if alerts == nil { alerts = Alerts(session: self) }
        photos.source = { await client.photo(id: $0) }
        try await client.sync()
        await refreshRooms()
        await refreshMyPhoto()
        await loadAll(client)
        await refreshPeople()
        follower = Task.detached { await client.run() }
        await alerts?.requestPermission()
    }

    /// Reads every room's messages and every admin room's waiting requests at once, so a slow
    /// network costs one round trip instead of one per room.
    private func loadAll(_ client: BuccanetClient) async {
        // The devices room stays out of the list, and a device waiting there shows in Devices.
        let adminRooms = await client.rooms().filter(\.admin).map(\.roomId)
        let roomIds = rooms.map(\.roomId)
        let (history, requests) = await (Self.messages(client, roomIds), Self.requests(client, adminRooms))
        messages.merge(history) { _, loaded in loaded }
        pending = requests
        activity = Dictionary(uniqueKeysWithValues: roomIds.map { ($0, client.activity(roomId: $0)) })
    }

    private nonisolated static func messages(_ client: BuccanetClient, _ roomIds: [String]) async -> [String: [ChatMessage]] {
        await withTaskGroup(of: (String, [ChatMessage]).self) { group in
            for roomId in roomIds {
                group.addTask { (roomId, (try? await client.messages(roomId: roomId, afterSeq: 0)) ?? []) }
            }
            return await group.reduce(into: [:]) { $0[$1.0] = $1.1 }
        }
    }

    private nonisolated static func requests(_ client: BuccanetClient, _ roomIds: [String]) async -> [PendingJoin] {
        await withTaskGroup(of: [PendingJoin].self) { group in
            for roomId in roomIds {
                group.addTask { (try? await client.pendingRequests(roomId: roomId)) ?? [] }
            }
            return await group.reduce(into: []) { $0 += $1 }
        }
    }

    func refreshRooms() async {
        guard let client else { return }
        // The person's devices room links its devices; it holds no conversation.
        rooms = await client.rooms().filter { !$0.devices }.sorted { $0.lastSeq > $1.lastSeq }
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
        alerts?.clear(id: request.requestId)
        await refreshRooms()
    }

    /// The Keychain refused the device's state; its reason stays in the log.
    fileprivate func saveFailed(_ error: Error) {
        Logger(subsystem: "chat.buccanet", category: "keychain").error("saving state failed: \(error.localizedDescription)")
        notice = "This device could not save its latest changes, so they may be lost when the app restarts."
    }

    fileprivate func apply(_ event: ClientEvent) async {
        alert(for: event)
        switch event {
        case let .message(message):
            await receive(message)
        case let .joinRequested(request):
            pending.removeAll { $0.requestId == request.requestId }
            pending.append(request)
        case let .roomUpdated(room):
            // A photo change arrives as a room update, from a member or from another of my devices.
            admitted(in: room)
            await refreshRooms()
            await refreshMyPhoto()
        case .joinedRoom, .leftRoom:
            await refreshRooms()
        case let .historyImported(roomId, count, sharedBy):
            await refreshMessages(roomId)
            notice = "\(sharedBy) shared \(count) earlier \(count == 1 ? "message" : "messages")."
        case .joinRejected:
            notice = "Your request to join was declined."
        case let .connection(isLive):
            live = isLive
        case .deviceUnknown:
            forget()
        case .contactsUpdated, .devicesUpdated, .invited:
            await applyPeople(event)
        case let .activity(roomId, activity):
            record(activity, in: roomId)
        case .error:
            // The run loop reports a lost connection here; the live state already shows it.
            break
        }
    }

    /// A request whose device is a member now was let in, by this device on its own, as for a
    /// contact it invited, or by another admin, so its card goes.
    private func admitted(in room: RoomInfo) {
        let members = Set(room.members.map(\.deviceId))
        for request in pending where request.roomId == room.roomId && members.contains(request.deviceId) {
            alerts?.clear(id: request.requestId)
        }
        pending.removeAll { $0.roomId == room.roomId && members.contains($0.deviceId) }
    }

    private func receive(_ message: ChatMessage) async {
        var list = messages[message.roomId] ?? []
        if !list.contains(where: { $0.seq == message.seq }) {
            list.append(message)
            messages[message.roomId] = list.sorted { $0.seq < $1.seq }
        }
        await refreshRooms()
    }
}

/// Bridges the SDK callbacks, which arrive on Rust threads, to the main actor.
private final class Host: BuccanetHost, @unchecked Sendable {
    private weak var session: Session?
    /// Set once the relay forgot the device, so the client's last saves stay out of the Keychain.
    private let retired = OSAllocatedUnfairLock(initialState: false)

    init(session: Session) {
        self.session = session
    }

    func onEvent(event: ClientEvent) {
        Task { @MainActor [weak session] in await session?.apply(event) }
    }

    func retire() {
        retired.withLock { $0 = true }
    }

    func saveState(state: Data) {
        if retired.withLock({ $0 }) { return }
        do {
            try Keychain.save(state)
        } catch {
            Task { @MainActor [weak session] in session?.saveFailed(error) }
        }
    }
}
