import SwiftUI
import MapKit

struct AppMap: View {
    let start: CLLocationCoordinate2D?
    var route: [CLLocationCoordinate2D] = []
    @Binding var isFollowing: Bool
    var spots: [Spot] = []
    var pending: CLLocationCoordinate2D? = nil
    var showsCircles = false
    var onSelect: (Spot) -> Void = { _ in }
    var onTap: ((CLLocationCoordinate2D) -> Void)? = nil
    var focus: MapFocus? = nil

    var body: some View {
        if Connectivity.shared.isOnline {
            CustomMap(
                start: start,
                route: route,
                isFollowing: $isFollowing,
                spots: spots,
                pending: pending,
                showsCircles: showsCircles,
                onSelect: onSelect,
                onTap: onTap,
                focus: focus
            )
        } else {
            OfflineMap(
                user: start,
                spots: spots,
                route: route,
                pending: pending,
                showsCircles: showsCircles,
                focus: focus,
                isFollowing: $isFollowing,
                onSelect: onSelect,
                onTap: onTap
            )
        }
    }
}

struct AppRouteMap: View {
    let route: [CLLocationCoordinate2D]
    let progress: Double
    var pins: [TripPin] = []

    var body: some View {
        if Connectivity.shared.isOnline {
            TripRouteMap(
                route: route,
                progress: progress,
                pins: pins
            )
        } else {
            OfflineMap(
                route: route,
                progress: progress,
                pins: pins,
                fitsContent: true,
                isFollowing: .constant(false)
            )
        }
    }
}

struct Projection {
    let center: MKMapPoint
    let scale: Double
    let size: CGSize

    var worldWidth: CGFloat { MKMapRect.world.width * scale }

    static func nearest(
        _ x: Double,
        to reference: Double
    ) -> Double {
        reference + (x - reference).remainder(dividingBy: MKMapRect.world.width)
    }

    static func wrapped(_ x: Double) -> Double {
        let world = MKMapRect.world
        let offset = (x - world.minX).truncatingRemainder(dividingBy: world.width)
        return world.minX + (offset < 0 ? offset + world.width : offset)
    }

    func screen(_ coordinate: CLLocationCoordinate2D) -> CGPoint {
        var point = MKMapPoint(coordinate)
        point.x = Self.nearest(point.x, to: center.x)
        return screen(point)
    }

    func line(_ coordinates: [CLLocationCoordinate2D]) -> [CGPoint] {
        var previous = center.x
        return coordinates.map {
            var point = MKMapPoint($0)
            point.x = Self.nearest(point.x, to: previous)
            previous = point.x
            return screen(point)
        }
    }

    private func screen(_ point: MKMapPoint) -> CGPoint {
        CGPoint(
            x: size.width / 2 + (point.x - center.x) * scale,
            y: size.height / 2 + (point.y - center.y) * scale
        )
    }

    func coordinate(_ screen: CGPoint) -> CLLocationCoordinate2D {
        MKMapPoint(
            x: Self.wrapped(center.x + (screen.x - size.width / 2) / scale),
            y: center.y + (screen.y - size.height / 2) / scale
        ).coordinate
    }
}

struct OfflineMap: View {
    private struct Flight {
        let center: MKMapPoint
        let fromSpan: Double
        let toSpan: Double
        var progress = 0.0
    }

    private static let minimumSpan = 100.0
    private static let maximumSpan = 16_000_000.0
    
    @State private var panned: MKMapPoint?
    @State private var span = 1000.0
    @State private var dragStart: (center: MKMapPoint, translation: CGSize)?
    @State private var zoomStart: (span: Double, point: MKMapPoint)?
    @State private var flight: Flight?
    @State private var flightTask: Task<Void, Never>?
    @GestureState private var isPinching = false
    
    var user: CLLocationCoordinate2D? = nil
    var spots: [Spot] = []
    var route: [CLLocationCoordinate2D] = []
    var progress = 1.0
    var pins: [TripPin] = []
    var pending: CLLocationCoordinate2D? = nil
    var showsCircles = false
    var fitsContent = false
    var focus: MapFocus? = nil
    @Binding var isFollowing: Bool
    var onSelect: (Spot) -> Void = { _ in }
    var onTap: ((CLLocationCoordinate2D) -> Void)? = nil

    private var anchor: CLLocationCoordinate2D? {
        user ?? route.first ?? spots.first?.coordinate ?? pins.first?.coordinate
    }

    var body: some View {
        GeometryReader {
            proxy in
            
            if let anchor, proxy.size.width > 0, proxy.size.height > 0 {
                content(projection(anchor, proxy.size))
            } else {
                Text(fitsContent ? "Nothing to map yet" : "Waiting for your location")
                    .font(.manropeRegular(Font.bodySmall))
                    .foregroundStyle(Color.textSecondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(Color.surface)
        .clipped()
        .onChange(of: focus?.id, initial: true) {
            guard let focus else {
                return
            }
            cancelFlight()
            panned = MKMapPoint(focus.coordinate)
            span = 400
            isFollowing = false
        }
        .onChange(of: isPinching) {
            if !isPinching { zoomStart = nil }
        }
        .onDisappear {
            flightTask?.cancel()
            flightTask = nil
            flight = nil
        }
    }

    // MARK: Camera

    private func projection(
        _ anchor: CLLocationCoordinate2D,
        _ size: CGSize
    ) -> Projection {
        let perMeter = MKMapPointsPerMeterAtLatitude(anchor.latitude)

        if fitsContent {
            var previous: Double?
            let points = (route + pins.map(\.coordinate)).map {
                coordinate in
                
                var point = MKMapPoint(coordinate)
                point.x = Projection.nearest(point.x, to: previous ?? point.x)
                previous = point.x
                return point
            }
            let xs = points.map(\.x), ys = points.map(\.y)
            if let minX = xs.min(), let maxX = xs.max(), let minY = ys.min(), let maxY = ys.max() {
                let width = max(maxX - minX, 200 * perMeter) * 1.4
                let height = max(maxY - minY, 200 * perMeter) * 1.4
                return Projection(
                    center: MKMapPoint(
                        x: Projection.wrapped((minX + maxX) / 2),
                        y: (minY + maxY) / 2
                    ),
                    scale: min(size.width / width, size.height / height),
                    size: size
                )
            }
        }

        var proposedCenter = panned ?? MKMapPoint(anchor)
        var proposedSpan = span

        if let flight {
            let t = flight.progress
            let eased = t * t * (3 - 2 * t)
            proposedSpan = flight.fromSpan * pow(flight.toSpan / flight.fromSpan, eased)

            let remaining = (1 - eased) * proposedSpan / flight.fromSpan
            let target = MKMapPoint(anchor)
            proposedCenter = MKMapPoint(
                x: target.x - (target.x - Projection.nearest(
                    flight.center.x, to: target.x
                )) * remaining,
                y: target.y - (target.y - flight.center.y) * remaining
            )
        }

        let effectiveSpan = min(proposedSpan, maxSpan(perMeter))
        let scale = size.width / (effectiveSpan * perMeter)

        return Projection(
            center: clamped(
                proposedCenter,
                scale: scale,
                size: size
            ),
            scale: scale,
            size: size
        )
    }

    private func maxSpan(_ perMeter: Double) -> Double {
        MKMapRect.world.width / perMeter
    }

    private func clamped(
        _ center: MKMapPoint,
        scale: Double,
        size: CGSize
    ) -> MKMapPoint {
        let world = MKMapRect.world
        let halfHeight = size.height / (2 * scale)
        let minY = world.minY + halfHeight
        let maxY = world.maxY - halfHeight

        return MKMapPoint(
            x: Projection.wrapped(center.x),
            y: minY < maxY
                ? min(max(center.y, minY), maxY)
                : world.midY
        )
    }

    // MARK: Recentering

    private func recenter(from map: Projection) {
        guard !fitsContent, let anchor else {
            return
        }
        cancelFlight()

        let perMeter = MKMapPointsPerMeterAtLatitude(anchor.latitude)
        let world = MKMapRect.world
        let target = MKMapPoint(anchor)
        let fromSpan = map.size.width / (map.scale * perMeter)
        let roomY = max(min(target.y - world.minY, world.maxY - target.y), 1)
        let requiredScale = map.size.height / (2 * roomY)
        let fittingSpan = map.size.width / (requiredScale * perMeter)
        let toSpan = max(min(fromSpan, fittingSpan), Self.minimumSpan)

        span = fromSpan
        panned = map.center
        flight = Flight(
            center: map.center,
            fromSpan: fromSpan,
            toSpan: toSpan
        )

        flightTask = Task {
            @MainActor in
            
            let start = Date()

            while !Task.isCancelled {
                let progress = min(Date().timeIntervalSince(start) / 0.45, 1)
                flight?.progress = progress
                if progress >= 1 { break }
                try? await Task.sleep(for: .milliseconds(8))
            }

            guard !Task.isCancelled else { return }
            span = toSpan
            panned = nil
            flight = nil
        }
    }

    private func cancelFlight() {
        flightTask?.cancel()
        flightTask = nil
        flight = nil
    }

    private func stopFlight(at map: Projection) {
        guard flight != nil, let anchor else { return }
        let perMeter = MKMapPointsPerMeterAtLatitude(anchor.latitude)
        span = map.size.width / (map.scale * perMeter)
        panned = map.center
        cancelFlight()
    }

    // MARK: Content

    private func content(_ map: Projection) -> some View {
        let perMeter = MKMapPointsPerMeterAtLatitude(map.center.coordinate.latitude)
        
        return ZStack {
            OfflineBasemap(map: map)
            
            Canvas {
                context, size in
                
                if showsCircles {
                    let radius = SpotStore.minimumDistance * perMeter * map.scale
                    for spot in spots {
                        let c = map.screen(spot.coordinate)
                        let circle = CGRect(x: c.x - radius, y: c.y - radius, width: radius * 2, height: radius * 2)
                        context.fill(Path(ellipseIn: circle), with: .color(Color.failure.opacity(0.3)))
                    }
                }

                if route.count > 1 && progress > 0 {
                    var path = Path()
                    path.addLines(map.line(route))
                    let visible = path.trimmedPath(from: 0, to: min(progress, 1))

                    for copy in -1...1 {
                        context.stroke(
                            visible.offsetBy(dx: CGFloat(copy) * map.worldWidth, dy: 0),
                            with: .color(Color.accent),
                            style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round)
                        )
                    }
                }
            }
            .contentShape(Rectangle())
            .gesture(pan(map))
            .simultaneousGesture(zoom(map))
            .onTapGesture {
                point in
                
                onTap?(map.coordinate(point))
            }

            if let user {
                Circle()
                    .fill(Color.blue)
                    .stroke(Color.white, lineWidth: 3)
                    .frame(width: Size.large, height: Size.large)
                    .position(map.screen(user))
                    .allowsHitTesting(false)
            }

            ForEach(spots) {
                spot in
                
                Button {
                    onSelect(spot)
                } label: {
                    marker
                }
                .overlay(alignment: .bottom) {
                    Text(spot.name)
                        .font(.manropeBold(Font.caption))
                        .foregroundStyle(Color.textPrimary)
                        .fixedSize()
                        .offset(y: Size.small)
                        .allowsHitTesting(false)
                }
                .position(map.screen(spot.coordinate))
            }

            ForEach(pins.filter { progress > 0 && progress >= $0.reachedAt }) { pin in
                marker.position(map.screen(pin.coordinate))
            }

            if let pending {
                marker.position(map.screen(pending))
            }
        }
        .onChange(of: isFollowing) {
            if isFollowing {
                recenter(from: map)
            } else {
                stopFlight(at: map)
            }
        }
    }

    private var marker: some View {
        Image(systemName: "mappin")
            .font(.system(size: Size.iconInline))
            .foregroundStyle(Color.surface)
            .frame(width: 32, height: 32)
            .background(Circle().fill(Color.accent).strokeBorder(Color.surface, lineWidth: 2))
            .frame(width: Size.tapTarget, height: Size.tapTarget)
            .contentShape(Rectangle())
    }

    // MARK: Gestures

    private func pan(_ map: Projection) -> some Gesture {
        DragGesture()
            .onChanged {
                value in
                
                guard !fitsContent else {
                    return
                }

                guard !isPinching else {
                    dragStart = nil
                    return
                }

                stopFlight(at: map)

                let start = dragStart ?? (center: map.center, translation: value.translation)
                dragStart = start

                let proposed = MKMapPoint(
                    x: start.center.x -
                        (value.translation.width - start.translation.width) / map.scale,
                    y: start.center.y -
                        (value.translation.height - start.translation.height) / map.scale
                )

                panned = clamped(
                    proposed,
                    scale: map.scale,
                    size: map.size
                )
                isFollowing = false
            }
            .onEnded {
                _ in
                
                dragStart = nil
            }
    }

    private func zoom(_ map: Projection) -> some Gesture {
        MagnifyGesture()
            .updating($isPinching) {
                _, pinching, _ in
                
                pinching = true
            }
            .onChanged {
                value in
                
                guard !fitsContent, let anchor else {
                    return
                }
                stopFlight(at: map)

                let perMeter = MKMapPointsPerMeterAtLatitude(anchor.latitude)
                let location = value.startLocation

                let start = zoomStart ?? (
                    span: map.size.width / (map.scale * perMeter),
                    point: MKMapPoint(map.coordinate(location))
                )
                zoomStart = start

                let upper = min(Self.maximumSpan, maxSpan(perMeter))
                let newSpan = min(max(start.span / value.magnification, Self.minimumSpan), upper)
                let scale = map.size.width / (newSpan * perMeter)

                let center = MKMapPoint(
                    x: start.point.x - (location.x - map.size.width / 2) / scale,
                    y: start.point.y - (location.y - map.size.height / 2) / scale
                )

                span = newSpan
                panned = clamped(center, scale: scale, size: map.size)
                isFollowing = false
            }
            .onEnded {
                _ in
                
                zoomStart = nil
            }
    }
}
