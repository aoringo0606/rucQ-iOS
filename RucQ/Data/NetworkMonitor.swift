import Foundation
import Network
import Observation

@MainActor @Observable
final class NetworkMonitor {
    static let shared = NetworkMonitor()

    private(set) var isOnline = true
    @ObservationIgnored private let monitor = NWPathMonitor()
    @ObservationIgnored private var listeners: [UUID: (Bool) -> Void] = [:]

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            Task { @MainActor in
                guard let self, self.isOnline != online else { return }
                self.isOnline = online
                for l in self.listeners.values { l(online) }
            }
        }
        monitor.start(queue: DispatchQueue(label: "rucq.network"))
    }

    @discardableResult
    func observe(_ handler: @escaping (Bool) -> Void) -> UUID {
        let id = UUID()
        listeners[id] = handler
        return id
    }

    func remove(_ id: UUID) { listeners[id] = nil }
}
