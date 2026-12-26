import CoreLocation
import Observation

@Observable
final class LocationManager: NSObject, CLLocationManagerDelegate {
    var coordinate: CLLocationCoordinate2D? = nil
    var status: CLAuthorizationStatus = .notDetermined
    
    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored var onLocation: ((CLLocation) -> Void)?
    
    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.activityType = .fitness
        manager.distanceFilter = 3
        manager.pausesLocationUpdatesAutomatically = false
        status = manager.authorizationStatus
    }
    
    func start() {
        if status == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else if status == .authorizedWhenInUse || status == .authorizedAlways {
            manager.startUpdatingLocation()
        }
    }
    
    func setRecording(_ on: Bool) {
        manager.allowsBackgroundLocationUpdates = on
        manager.showsBackgroundLocationIndicator = on
        manager.pausesLocationUpdatesAutomatically = !on
    }
    
    func firstFix() async -> CLLocationCoordinate2D {
        while status == .notDetermined && coordinate == nil && !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(200))
        }
        var tries = 0
        while
            coordinate == nil
            && tries < 25
            && status != .denied
            && status != .restricted
        {
            try? await Task.sleep(for: .milliseconds(200))
            tries += 1
        }
        let found = coordinate ?? Demo.fallback
        coordinate = found
        return found
    }
    
    // Delegate methods
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        status = manager.authorizationStatus
        if status == .authorizedWhenInUse || status == .authorizedAlways {
            manager.startUpdatingLocation()
        }
    }

    func locationManager(
        _ manager: CLLocationManager,
        didUpdateLocations locations: [CLLocation]
    ) {
        if let latest = locations.last {
            coordinate = latest.coordinate
            for location in locations where
                location.horizontalAccuracy >= 0
                && location.horizontalAccuracy <= 30 {
                onLocation?(location)
            }
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("location error:", error)
    }
}
