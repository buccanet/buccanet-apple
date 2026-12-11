import Foundation
import Network
import Observation

/// Whether the device has a network path at all, so the app can say Offline rather than
/// Connecting while no relay can be reached.
@MainActor
@Observable
final class NetworkWatch {
    private(set) var online = true
    @ObservationIgnored private let monitor = NWPathMonitor()

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            Task { @MainActor in self?.online = online }
        }
        monitor.start(queue: DispatchQueue(label: "chat.buccanet.network"))
    }

    deinit {
        monitor.cancel()
    }
}

/// What the app says about its link to the relay, quietly, while it is not live.
enum ConnectionState: Equatable {
    case live
    case connecting
    case offline

    /// The line the room list and the conversation show, none while live.
    var label: String? {
        switch self {
        case .live: nil
        case .connecting: String(localized: "Connecting…")
        case .offline: String(localized: "Offline")
        }
    }
}

extension Session {
    var connection: ConnectionState {
        if live { return .live }
        return network.online ? .connecting : .offline
    }
}
