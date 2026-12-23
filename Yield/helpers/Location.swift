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
        #if DEBUG
        if let mock = Debug.mockCoordinate {
            coordinate = mock
            status = Debug.mockStatus
        }
        #endif
    }
    
    private var isMocked: Bool {
        #if DEBUG
        return Debug.mockCoordinate != nil
        #else
        return false
        #endif
    }
    
    func start() {
        guard !isMocked else { return }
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
    
    // Delegate methods
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard !isMocked else { return }
        status = manager.authorizationStatus
        if status == .authorizedWhenInUse || status == .authorizedAlways {
            manager.startUpdatingLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard !isMocked else { return }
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
