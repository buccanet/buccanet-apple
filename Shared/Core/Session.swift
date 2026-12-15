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
    /// The rooms, most recently active first as the core orders them.
    var rooms: [RoomInfo] = []
    var pending: [PendingJoin] = []
    /// The join requests this device sent that still wait for an admin, kept by the core across
    /// restarts; each leaves when its room arrives or the request is turned down.
    var waitingJoins: [JoinPending] = []
    /// The person's contacts, the persons it blocked, its devices, and the invitations waiting for an answer.
    var contacts: [Contact] = []
    var blocked: [Contact] = []
    var devices: [DeviceInfo] = []
    var invitations: [Invitation] = []
    /// Presence, typing and read positions of each room's members, by room.
    var activity: [String: [Activity]] = [:]
    /// The lists the person sorts rooms into, on every device of the person.
    var lists: [ChatList] = []
    /// Texts a room took with it when the person left it or was removed, until the person copies
    /// or dismisses them.
    var lostTexts: LostTexts?
    /// How direct chats and groups notify unless a room has its own level, once read.
    var notificationDefaults: NotificationDefaults?
    /// A message to show once its room opens, from a quote, a star, a search or a notification.
    var jumpTarget: (roomId: String, messageId: String)?
    /// An edit the relay refused, whose text goes back into its room's composer.
    var refusedEdit: (roomId: String, messageId: String, text: String)?
    /// The room the list shows, set from outside the list when Message opens a direct chat.
    var selectedRoom: String? {
        didSet { clearSeenRoom() }
    }
    /// True while the stream to the relay is open.
    var live = false
    let network = NetworkWatch()
    /// True while a window of the app is in front; a message for the room on screen then needs no alert.
    var active = true {
        didSet { clearSeenRoom() }
    }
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
    @ObservationIgnored private var booting: Task<Void, Never>?
    @ObservationIgnored var alerts: Alerts?
    /// The read of the rooms the current burst of events shares.
    @ObservationIgnored private var roomsRead: Task<Void, Never>?
    /// Set when the rooms are asked for again while a read is under way.
    @ObservationIgnored private var roomsAgain = false
    /// The conversations on screen, by room, which the core's events keep current.
    @ObservationIgnored var timelines: [String: Timeline] = [:]

    /// Set per build configuration in project.yml: the local relay in Debug, production in Release.
    var relayURL: String {
        guard let url = Bundle.main.object(forInfoDictionaryKey: "BuccanetRelayURL") as? String, !url.isEmpty else {
            preconditionFailure("BuccanetRelayURL is missing from Info.plist; project.yml sets it per configuration.")
        }
        return url
    }

    /// Opens the saved device once. The window and a notification's reply may both ask at launch;
    /// the second waits for the first, and an open device stays as it is.
    func boot() async {
        if let booting { return await booting.value }
        guard client == nil else { return }
        let task = Task { await openSavedDevice() }
        booting = task
        await task.value
        booting = nil
    }

    private func openSavedDevice() async {
        status = .loading
        Keychain.prepareForTests()
        guard let stored = Keychain.load() else {
            status = .needsDevice
            return
        }
        do {
            await start(try BuccanetClient.restore(state: stored, host: newHost()))
        } catch {
            status = .failed(ErrorWording.message(for: error))
        }
    }

    /// Registers the device; a registration failure stays with the caller, the onboarding view.
    func createDevice(name: String) async throws {
        await start(try await BuccanetClient.register(relayUrl: relayURL, name: name, kind: .human, host: newHost()))
    }

    private func newHost() -> Host {
        let host = Host(session: self)
        self.host = host
        return host
    }

    /// Only the relay's device_unknown, which the stream reports, means the device is gone: its blob moves to an archive in
    /// the Keychain, no later save writes it back, and onboarding offers a new device.
    private func forget() {
        close()
        do {
            try Keychain.archive()
            forgotten = String(localized: "The relay no longer knows this device. Its keys are set aside in the Keychain, and you can create a new device.")
        } catch {
            forgotten = String(localized: "The relay no longer knows this device, and its keys could not be set aside in the Keychain.")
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
        MediaFolder.erase()
        do {
            try Keychain.eraseAll()
            notice = String(localized: "This device is deleted.")
        } catch {
            notice = String(localized: "This device is deleted, and the Keychain kept its keys: \(error.localizedDescription)")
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
        timelines = [:]
        live = false
        pending = []
        waitingJoins = []
        activity = [:]
        contacts = []
        blocked = []
        devices = []
        invitations = []
        lists = []
        notificationDefaults = nil
        lostTexts = nil
        jumpTarget = nil
        refusedEdit = nil
        selectedRoom = nil
    }

    /// Shows what the device saved at once, then follows the relay: the open stream syncs first
    /// and reconnects by itself, so a relay out of reach leaves the app usable and catching up.
    private func start(_ client: BuccanetClient) async {
        self.client = client
        me = (client.deviceId(), client.name())
        forgotten = nil
        if alerts == nil { alerts = Alerts(session: self) }
        keepMedia(client)
        photos.source = { await client.photo(id: $0) }
        await refreshRooms()
        activity = Dictionary(uniqueKeysWithValues: rooms.map { ($0.roomId, client.activity(roomId: $0.roomId)) })
        status = .ready
        await refreshMyPhoto()
        await refreshPeople()
        lists = await client.lists()
        follower = Task.detached { await client.run() }
        if await alerts?.requestPermission() == true { registerForPushes() }
    }

    /// Names the folder for attachments and older history before the client follows the relay.
    private func keepMedia(_ client: BuccanetClient) {
        do {
            client.setMediaDir(path: try MediaFolder.url().path)
        } catch {
            Logger(subsystem: "chat.buccanet", category: "media").error("no media folder: \(error.localizedDescription)")
        }
    }

    /// Once the stream is open the device caught up: the rooms and each admin room's waiting
    /// requests are read again, all rooms at once, so a slow network costs one round trip.
    private func caughtUp() async {
        guard let client else { return }
        await refreshRooms()
        // The devices room stays out of the list, and a device waiting there shows in Devices.
        await refreshPending()
        await refreshWaitingJoins()
        await refreshPeople()
    }

    /// Reads from the core the join requests this device still waits on.
    func refreshWaitingJoins() async {
        guard let client else { return }
        waitingJoins = await client.waitingJoins()
    }

    /// Reads the waiting join requests of every room this device administers from the core. A
    /// room the person left takes its requests with it, so the list rebuilds them after a leave.
    func refreshPending() async {
        guard let client else { return }
        let adminRooms = await client.rooms().filter(\.admin).map(\.roomId)
        pending = await Self.requests(client, adminRooms)
    }

    private nonisolated static func requests(_ client: BuccanetClient, _ roomIds: [String]) async -> [PendingJoin] {
        await withTaskGroup(of: [PendingJoin].self) { group in
            for roomId in roomIds {
                group.addTask { (try? await client.pendingRequests(roomId: roomId)) ?? [] }
            }
            return await group.reduce(into: []) { $0 += $1 }
        }
    }

    /// Reads the rooms again. A burst of events asks many times at once; the asks of one run loop
    /// turn share one read, so the list updates once for the whole burst. An ask that comes while
    /// a read is under way gets a read of its own after it, so a change the core made meanwhile
    /// is never missed.
    func refreshRooms() async {
        if let pending = roomsRead {
            roomsAgain = true
            return await pending.value
        }
        let read = Task { @MainActor in
            repeat {
                roomsAgain = false
                await Task.yield()
                guard let client else { break }
                // The person's devices room links its devices; it holds no conversation.
                rooms = await client.rooms().filter { !$0.devices }
            } while roomsAgain
            roomsRead = nil
        }
        roomsRead = read
        await read.value
    }

    func invite(_ roomId: String) async throws -> String {
        guard let client else { return "" }
        return try await client.createInvite(roomId: roomId)
    }

    /// What an invite link says of its room, before joining it.
    func previewInvite(_ link: String) async throws -> RoomPreview {
        guard let client else { throw BuccanetError.Failed(reason: "no device", code: nil) }
        return try await client.previewInvite(link: link)
    }

    func join(link: String) async throws {
        guard let client else { return }
        _ = try await client.join(link: link)
        await refreshWaitingJoins()
    }

    func decide(_ request: PendingJoin, approve: Bool) async throws {
        guard let client else { return }
        if approve {
            try await client.approve(roomId: request.roomId, requestId: request.requestId)
        } else {
            try await client.reject(roomId: request.roomId, requestId: request.requestId)
        }
        closeJoin(request.requestId)
        await refreshRooms()
    }

    /// A join request no longer waits: its card and its notification go.
    private func closeJoin(_ requestId: String) {
        pending.removeAll { $0.requestId == requestId }
        alerts?.clear(id: requestId)
    }

    /// The Keychain refused the device's state; its reason stays in the log.
    fileprivate func saveFailed(_ error: Error) {
        Logger(subsystem: "chat.buccanet", category: "keychain").error("saving state failed: \(error.localizedDescription)")
        notice = String(localized: "This device could not save its latest changes, so they may be lost when the app restarts.")
    }

    /// Rooms joined, changed or left, and the requests waiting in them.
    private func applyRooms(_ event: ClientEvent) async {
        switch event {
        case let .joinRequested(request):
            pending.removeAll { $0.requestId == request.requestId }
            pending.append(request)
        case .roomUpdated:
            // A photo change arrives as a room update, from a member or from another of my devices.
            await refreshRooms()
            await refreshMyPhoto()
        case .joinedRoom:
            await refreshRooms()
            await refreshWaitingJoins()
        case let .leftRoom(roomId, title, unsent):
            // Texts still queued there, and the draft, would otherwise go without a word. A direct
            // chat has no title: it is named after the other person, as the list named it.
            if !unsent.isEmpty {
                let name = title ?? rooms.first { $0.roomId == roomId }?.name ?? String(localized: "a room")
                lostTexts = LostTexts(room: name, texts: unsent)
            }
            await refreshRooms()
            await refreshPending()
        default:
            break
        }
    }

    fileprivate func apply(_ event: ClientEvent) async {
        await alert(for: event)
        switch event {
        case .message, .outgoing, .delivery, .messageUpdated, .messagesRemoved, .transfer, .changeRefused:
            await applyMessages(event)
        case .reactionReceived:
            // Shown as a notification by `alert(for:)` above.
            break
        case let .listsUpdated(lists):
            self.lists = lists
        case .joinRequested, .roomUpdated, .joinedRoom, .leftRoom:
            await applyRooms(event)
        case let .historyImported(roomId, count, sharedBy):
            await reloadTimeline(roomId)
            notice = String(localized: "\(sharedBy) shared \(count) earlier messages.")
        case .joinRejected:
            // An admin turned the request down, or closed the room while it waited.
            notice = String(localized: "Your request to join was turned down. Ask a member for a new invite if you still want to join.")
            await refreshWaitingJoins()
        case let .joinClosed(_, requestId):
            closeJoin(requestId)
        case let .connection(isLive):
            live = isLive
            if isLive { await caughtUp() }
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
