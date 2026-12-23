import SwiftUI
import MapKit

struct TripPin: Identifiable {
    let id: Int64
    let coordinate: CLLocationCoordinate2D
    let reachedAt: Double
}

struct TripRouteMap: UIViewRepresentable {
    let route: [CLLocationCoordinate2D]
    let progress: Double
    var pins: [TripPin] = []

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()

        map.delegate = context.coordinator
        map.mapType = .satellite

        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        let coordinator = context.coordinator

        coordinator.progress = progress

        if !coordinator.matches(route) {
            map.removeOverlays(map.overlays)
            coordinator.renderer = nil
            coordinator.route = route

            guard route.count > 1 else {
                return
            }

            let polyline = MKPolyline(
                coordinates: route,
                count: route.count
            )

            map.addOverlay(polyline)

            let rect = polyline.boundingMapRect
            let first = route[0]

            let minimum = 200 * MKMapPointsPerMeterAtLatitude(first.latitude)
            let margin = max(rect.width, rect.height, minimum) * 0.2

            map.setVisibleMapRect(
                rect.insetBy(dx: -margin, dy: -margin),
                animated: false
            )
        }

        coordinator.renderer?.progress = progress
        coordinator.updatePins(pins, on: map)
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var route: [CLLocationCoordinate2D] = []
        var progress = 0.0
        var renderer: ProgressPolylineRenderer?

        private var shown: [Int64: MKPointAnnotation] = [:]

        func updatePins(_ pins: [TripPin], on map: MKMapView) {
            for pin in pins {
                let isReached = progress > 0 && progress >= pin.reachedAt

                if isReached && shown[pin.id] == nil {
                    let annotation = MKPointAnnotation()
                    annotation.coordinate = pin.coordinate
                    shown[pin.id] = annotation
                    map.addAnnotation(annotation)

                    if route.count < 2 && shown.count == 1 {
                        map.setRegion(MKCoordinateRegion(
                            center: pin.coordinate,
                            latitudinalMeters: 200,
                            longitudinalMeters: 200
                        ), animated: false)
                    }
                } else if !isReached, let annotation = shown.removeValue(forKey: pin.id) {
                    map.removeAnnotation(annotation)
                }
            }
        }

        func mapView(
            _ mapView: MKMapView,
            viewFor annotation: MKAnnotation
        ) -> MKAnnotationView? {
            guard annotation is MKPointAnnotation else {
                return nil
            }
            let view = MKAnnotationView(
                annotation: annotation,
                reuseIdentifier: nil
            )
            view.frame = CGRect(x: 0, y: 0, width: 32, height: 32)
            view.displayPriority = .required

            let config = UIImage.SymbolConfiguration(pointSize: Size.iconInline)
            let circle = UIImageView(image: UIImage(
                systemName: "mappin",
                withConfiguration: config
            ))
            circle.frame = view.bounds
            circle.contentMode = .center
            circle.tintColor = UIColor(Color.surface)
            circle.backgroundColor = UIColor(Color.accent)
            circle.layer.cornerRadius = view.bounds.width / 2
            circle.layer.borderWidth = 2
            circle.layer.borderColor = UIColor(Color.surface)
                .resolvedColor(with: mapView.traitCollection)
                .cgColor
            view.addSubview(circle)
            return view
        }

        func mapView(_ mapView: MKMapView, didAdd views: [MKAnnotationView]) {
            guard !UIAccessibility.isReduceMotionEnabled else {
                return
            }
            for view in views {
                view.transform = CGAffineTransform(scaleX: 0.1, y: 0.1)
                UIView.animate(
                    withDuration: 0.5,
                    delay: 0,
                    usingSpringWithDamping: 0.5,
                    initialSpringVelocity: 0
                ) {
                    view.transform = .identity
                }
            }
        }

        func matches(_ other: [CLLocationCoordinate2D]) -> Bool {
            guard route.count == other.count else {
                return false
            }

            return zip(route, other).allSatisfy {
                $0.latitude == $1.latitude &&
                $0.longitude == $1.longitude
            }
        }

        func mapView(
            _ mapView: MKMapView,
            rendererFor overlay: MKOverlay
        ) -> MKOverlayRenderer {
            guard let polyline = overlay as? MKPolyline else {
                return MKOverlayRenderer(overlay: overlay)
            }

            let renderer = ProgressPolylineRenderer(polyline: polyline)
            renderer.progress = progress

            self.renderer = renderer

            return renderer
        }
    }
}

// MARK: Progress Renderer

final class ProgressPolylineRenderer: MKOverlayPathRenderer {
    private let polyline: MKPolyline

    var progress = 0.0 {
        didSet {
            setNeedsDisplay()
        }
    }

    init(polyline: MKPolyline) {
        self.polyline = polyline
        super.init(overlay: polyline)
    }

    override func createPath() {
        let path = CGMutablePath()

        let points = polyline.points()
        let count = polyline.pointCount

        guard count > 1, progress > 0 else {
            self.path = path
            return
        }

        var lengths: [Double] = []

        for index in 0..<(count - 1) {
            lengths.append(
                points[index].distance(to: points[index + 1])
            )
        }

        var remaining = lengths.reduce(0, +) * min(progress, 1)

        path.move(to: point(for: points[0]))

        for (index, length) in lengths.enumerated() {
            let a = points[index]
            let b = points[index + 1]

            if length == 0 {
                path.addLine(to: point(for: b))
                continue
            }

            if remaining >= length {
                path.addLine(to: point(for: b))
                remaining -= length
            } else {
                let t = remaining / length

                let partial = MKMapPoint(
                    x: a.x + (b.x - a.x) * t,
                    y: a.y + (b.y - a.y) * t
                )

                path.addLine(to: point(for: partial))
                break
            }
        }

        self.path = path
    }

    override func draw(
        _ mapRect: MKMapRect,
        zoomScale: MKZoomScale,
        in context: CGContext
    ) {
        createPath()

        guard let path else {
            return
        }

        let scale = max(zoomScale, 0.0001)

        context.saveGState()

        context.setAllowsAntialiasing(true)
        context.setShouldAntialias(true)
        context.setLineCap(.round)
        context.setLineJoin(.round)

        context.addPath(path)
        context.setStrokeColor(UIColor(Color.onImage).cgColor)
        context.setLineWidth(21 / scale)
        context.strokePath()

        context.addPath(path)
        context.setStrokeColor(UIColor(Color.accent).cgColor)
        context.setLineWidth(12 / scale)
        context.strokePath()

        context.restoreGState()
    }
}
