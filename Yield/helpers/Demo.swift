import CoreLocation

nonisolated enum Demo {
    nonisolated(unsafe) static var isOn = false

    static var fallback: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: 43.5448, longitude: -80.2482)
    }

    static var now: Date { .now }
}
