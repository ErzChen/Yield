import Foundation
import ActivityKit

nonisolated struct TripAttributes: ActivityAttributes {
    nonisolated struct ContentState: Codable, Hashable {
        var meters: Double
        var spots: Int
        var finds: Int
    }

    let tripId: Int64
    let startedAt: Date
}

enum TripAction: String {
    case open, start, log, pin, camera, end

    var url: URL { URL(string: "yield://widget/\(rawValue)")! }

    init?(url: URL) {
        guard url.scheme == "yield", url.host() == "widget" else {
            return nil
        }
        self.init(rawValue: url.lastPathComponent)
    }
}
