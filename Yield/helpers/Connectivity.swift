import Foundation
import Network
import Observation

@Observable
final class Connectivity {
    static let shared = Connectivity()

    private(set) var isOnline = false

    @ObservationIgnored private let monitor = NWPathMonitor()

    private init() {
        monitor.pathUpdateHandler = {
            [weak self] path in
            
            let online = path.status == .satisfied
            Task { @MainActor [weak self] in
                self?.isOnline = online
            }
        }
        monitor.start(queue: DispatchQueue(label: "yield.network"))
    }
}
