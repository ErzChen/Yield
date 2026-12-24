import Foundation
import ActivityKit

nonisolated enum Units: String, Codable, Hashable, CaseIterable {
    case auto = "Auto"
    case metric = "Metric"
    case imperial = "Imperial"

    static let key = "units"

    static var current: Units {
        Units(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .auto
    }

    var usesMiles: Bool {
        switch self {
        case .auto: return Locale.current.measurementSystem != .metric
        case .metric: return false
        case .imperial: return true
        }
    }

    func distance(_ meters: Double) -> String {
        let length = Measurement(value: meters, unit: UnitLength.meters)

        if self == .auto {
            return length.formatted(.measurement(width: .abbreviated, usage: .road))
        }

        let isShort = meters < (usesMiles ? 160 : 1000)
        let unit: UnitLength = usesMiles
            ? (isShort ? .feet : .miles)
            : (isShort ? .meters : .kilometers)

        return length.converted(to: unit).formatted(.measurement(
            width: .abbreviated,
            usage: .asProvided,
            numberFormatStyle: .number.precision(.fractionLength(isShort ? 0 : 1))
        ))
    }
}

nonisolated struct TripAttributes: ActivityAttributes {
    nonisolated struct ContentState: Codable, Hashable {
        var meters: Double
        var spots: Int
        var finds: Int
        var units: Units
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
