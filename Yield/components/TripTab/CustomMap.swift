import SwiftUI
import MapKit

private final class SpotAnnotation: MKPointAnnotation {
    var spot: Spot?
}

struct MapFocus {
    let id = UUID()
    let coordinate: CLLocationCoordinate2D
}

struct CustomMap: UIViewRepresentable {
    let start: CLLocationCoordinate2D?
    var route: [CLLocationCoordinate2D] = []
    @Binding var isFollowing: Bool
    var spots: [Spot] = []
    var pending: CLLocationCoordinate2D? = nil
    var showsCircles = false
    var onSelect: (Spot) -> Void = { _ in }
    var onTap: ((CLLocationCoordinate2D) -> Void)? = nil
    var focus: MapFocus? = nil

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.showsUserLocation = true
        map.preferredConfiguration = MKImageryMapConfiguration(elevationStyle: .flat)

        let tap = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.tapped)
        )
        tap.delegate = context.coordinator
        map.addGestureRecognizer(tap)
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self

        if !coordinator.hasStarted, let start {
            coordinator.hasStarted = true
            
            map.setRegion(MKCoordinateRegion(
                center: start,
                latitudinalMeters: 100,
                longitudinalMeters: 100
            ), animated: false)
        }
        
        if coordinator.hasStarted
            && isFollowing
            && map.userTrackingMode == .none {
            
            map.setUserTrackingMode(.follow, animated: true)
        }
        
        coordinator.drawRoute(on: map)
        coordinator.drawSpots(on: map)
        coordinator.moveToFocus(on: map)
    }

    final class Coordinator:
        NSObject,
        MKMapViewDelegate,
        UIGestureRecognizerDelegate {
        
        var parent: CustomMap
        var hasStarted = false
        private var pointCount = 0
        private var spotKey = ""
        private var focusId: UUID?

        init(_ parent: CustomMap) {
            self.parent = parent
        }
        
        func moveToFocus(on map: MKMapView) {
            guard let focus = parent.focus, focus.id != focusId else {
                return
            }
            focusId = focus.id
            hasStarted = true
            map.setUserTrackingMode(.none, animated: false)
            map.setRegion(MKCoordinateRegion(
                center: focus.coordinate,
                latitudinalMeters: 200,
                longitudinalMeters: 200
            ), animated: true)
        }

        func drawRoute(on map: MKMapView) {
            let route = parent.route
            guard route.count != pointCount else {
                return
            }
            pointCount = route.count
            map.removeOverlays(map.overlays.filter { $0 is MKPolyline })
            if route.count > 1 {
                let outline = MKPolyline(coordinates: route, count: route.count)
                outline.title = "outline"
                map.addOverlay(outline)
                map.addOverlay(MKPolyline(coordinates: route, count: route.count))
            }
        }

        func drawSpots(on map: MKMapView) {
            let spots = parent.spots.map { "\($0.id ?? 0) \($0.name)" }.joined()
            let pending = parent.pending.map { "\($0.latitude),\($0.longitude)" } ?? ""
            let key = "\(spots)|\(pending)|\(parent.showsCircles)"
            guard key != spotKey else {
                return
            }
            spotKey = key

            map.removeAnnotations(map.annotations.filter { $0 is SpotAnnotation })
            map.removeOverlays(map.overlays.filter { $0 is MKCircle })

            for spot in parent.spots {
                let pin = SpotAnnotation()
                pin.spot = spot
                pin.title = spot.name
                pin.coordinate = spot.coordinate
                map.addAnnotation(pin)
                if parent.showsCircles {
                    map.addOverlay(MKCircle(center: spot.coordinate, radius: SpotStore.minimumDistance))
                }
            }
            if let coordinate = parent.pending {
                let pin = SpotAnnotation()
                pin.title = "New spot"
                pin.coordinate = coordinate
                map.addAnnotation(pin)
            }
        }

        @objc func tapped(_ gesture: UITapGestureRecognizer) {
            guard let map = gesture.view as? MKMapView else {
                return
            }
            let point = gesture.location(in: map)
            parent.onTap?(map.convert(point, toCoordinateFrom: map))
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            var view = touch.view
            while let current = view {
                if current is MKAnnotationView {
                    return false
                }
                view = current.superview
            }
            return true
        }

        func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
            guard let pin = view.annotation as? SpotAnnotation else {
                return
            }
            mapView.deselectAnnotation(pin, animated: false)
            if let spot = pin.spot {
                parent.onSelect(spot)
            }
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard annotation is SpotAnnotation else {
                return nil
            }
            let view = MKAnnotationView(annotation: annotation, reuseIdentifier: nil)
            view.frame = CGRect(x: 0, y: 0, width: Size.tapTarget, height: Size.tapTarget)

            let config = UIImage.SymbolConfiguration(pointSize: Size.iconInline)
            let circle = UIImageView(image: UIImage(systemName: "mappin", withConfiguration: config))
            circle.frame = view.bounds.insetBy(dx: 6, dy: 6)
            circle.contentMode = .center
            circle.tintColor = UIColor(Color.surface)
            circle.backgroundColor = UIColor(Color.accent)
            circle.layer.cornerRadius = circle.frame.width / 2
            circle.layer.borderWidth = 2
            circle.layer.borderColor = UIColor(Color.surface).resolvedColor(with: mapView.traitCollection).cgColor
            view.addSubview(circle)

            let label = UILabel(frame: CGRect(x: -38, y: Size.tapTarget - 4, width: 120, height: 16))
            label.text = annotation.title ?? nil
            label.font = .systemFont(ofSize: Font.caption, weight: .semibold)
            label.textColor = .white
            label.textAlignment = .center
            label.layer.shadowOpacity = 0.8
            label.layer.shadowRadius = 2
            label.layer.shadowOffset = .zero
            view.addSubview(label)
            return view
        }

        func mapView(_ mapView: MKMapView, didChange mode: MKUserTrackingMode, animated: Bool) {
            Task {
                parent.isFollowing = mode != .none
            }
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let circle = overlay as? MKCircle {
                let renderer = MKCircleRenderer(circle: circle)
                renderer.fillColor = UIColor(Color.failure.opacity(0.3))
                return renderer
            }
            guard let line = overlay as? MKPolyline else {
                return MKOverlayRenderer(overlay: overlay)
            }
            let renderer = MKPolylineRenderer(polyline: line)
            let isOutline = line.title == "outline"
            renderer.strokeColor = UIColor(isOutline ? Color.onImage : Color.accent)
            renderer.lineWidth = isOutline ? 7 : 4
            return renderer
        }
    }
}
