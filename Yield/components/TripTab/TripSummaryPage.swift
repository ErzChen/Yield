import SwiftUI
import MapKit

private struct CountingText: View, Animatable {
    var value: Double
    let format: (Double) -> String

    nonisolated var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text(format(value))
    }
}

struct TripSummaryPage: View {
    @Environment(SpotStore.self) private var store

    @State private var points: [TripPoint] = []
    @State private var logs: [TripLog] = []
    @State private var pins: [TripPin] = []
    @State private var animationStart = Date.distantFuture
    @State private var isFinished = false
    @State private var run = 0

    let trip: Trip

    private let animationDuration = 1.0

    private var route: [CLLocationCoordinate2D] {
        points.map {
            CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Size.large) {
            Text(trip.startedAt.formatted(date: .abbreviated, time: .shortened))
                .font(.besleyMedium(Font.title))
                .foregroundStyle(Color.textPrimary)

            TimelineView(.animation(
                minimumInterval: 1.0 / 60.0,
                paused: isFinished
            )) {
                timeline in

                replay(at: timeline.date)
            }

            CustomButton("Replay") {
                Tutorial.shared.complete(.replay)
                animationStart = .distantFuture
                isFinished = false
                run += 1
            }
        }
        .padding(Size.pagePadding)
        .background(Color.background)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            DismissButton()
        }
        .task(id: run) {
            await load()
            animationStart = .now
            isFinished = false

            try? await Task.sleep(for: .seconds(animationDuration))
            if !Task.isCancelled {
                isFinished = true
            }
        }
    }
    
    // MARK: Content
    
    private func replay(at date: Date) -> some View {
        let elapsed = max(date.timeIntervalSince(animationStart), 0)
        let progress = isFinished ? 1 : min(elapsed / animationDuration, 1)

        let end = trip.endedAt ?? trip.startedAt
        let tripSeconds = end.timeIntervalSince(trip.startedAt) * progress
        let now = progress == 1 ? end : trip.startedAt.addingTimeInterval(tripSeconds)

        let walked = points.filter { progress == 1 || $0.time <= now }.count
        let total = pathMeters(route)
        let soFar = pathMeters(Array(route.prefix(walked)))

        let pastLogs = logs.filter { progress == 1 || $0.time <= now }
        let spotCount = store.spotIds(createdFrom: trip.startedAt, to: now)
            .union(pastLogs.map(\.spotId))
            .count

        return VStack(spacing: Size.large) {
            AppRouteMap(
                route: route,
                progress: total > 0 ? soFar / total : progress,
                pins: pins
            )
            .clipShape(RoundedRectangle(cornerRadius: Radius.card))

            HStack {
                TripStat("Time", Text(timeText(Int(tripSeconds))))
                TripStat("Distance", Text(formatDistance(soFar)))
                TripStat("Spots", counter(Double(spotCount)) { "\(Int($0))" })
                TripStat("Finds", counter(Double(pastLogs.reduce(0) { $0 + $1.amount })) { "\(Int($0))" })
            }
            .id(run)
            .monospacedDigit()
            .cardStyle()
        }
    }

    private func counter(_ value: Double, format: @escaping (Double) -> String) -> some View {
        CountingText(value: value, format: format)
            .animation(.linear(duration: 0.3), value: value)
    }
    
    // MARK: Helpers

    private func timeText(_ seconds: Int) -> String {
        let time = Duration.seconds(seconds)
        return seconds < 3600
            ? time.formatted(.time(pattern: .minuteSecond))
            : time.formatted(.time(pattern: .hourMinuteSecond))
    }

    private func load() async {
        guard let id = trip.id else {
            return
        }
        points = (try? await UserDatabase.shared.fetchTripPoints(tripId: id)) ?? []
        logs = (try? await UserDatabase.shared.fetchTripLogs(tripId: id)) ?? []
        pins = makePins()
    }

    private func makePins() -> [TripPin] {
        let path = route.map { MKMapPoint($0) }

        var travelled: [Double] = path.isEmpty ? [] : [0]
        for (a, b) in zip(path, path.dropFirst()) {
            travelled.append((travelled.last ?? 0) + a.distance(to: b))
        }
        let total = travelled.last ?? 0

        let ids = store.spotIds(
            createdFrom: trip.startedAt,
            to: trip.endedAt ?? trip.startedAt
        ).union(logs.map(\.spotId))

        return store.spots.compactMap { spot -> TripPin? in
            guard let id = spot.id, ids.contains(id) else {
                return nil
            }
            let here = MKMapPoint(spot.coordinate)
            let closest = path.indices.min {
                path[$0].distance(to: here) < path[$1].distance(to: here)
            }
            let reachedAt = closest.map { total > 0 ? travelled[$0] / total : 0 } ?? 0

            return TripPin(id: id, coordinate: spot.coordinate, reachedAt: reachedAt)
        }
    }
}
