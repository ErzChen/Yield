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
        let total = meters(route)
        let soFar = meters(Array(route.prefix(walked)))

        let pastLogs = logs.filter { progress == 1 || $0.time <= now }
        let spotCount = store.spotIds(createdFrom: trip.startedAt, to: now)
            .union(pastLogs.map(\.spotId))
            .count

        return VStack(spacing: Size.large) {
            TripRouteMap(
                route: route,
                progress: total > 0 ? soFar / total : 0
            )
            .clipShape(RoundedRectangle(cornerRadius: Radius.card))

            HStack {
                stat("Time", Text(timeText(Int(tripSeconds))))
                stat("Distance", counter(soFar, format: distanceText))
                stat("Spots", counter(Double(spotCount)) { "\(Int($0))" })
                stat("Finds", counter(Double(pastLogs.reduce(0) { $0 + $1.amount })) { "\(Int($0))" })
            }
            .id(run)
            .monospacedDigit()
            .cardStyle()
        }
    }
    
    private func stat(_ label: String, _ value: some View) -> some View {
        VStack(spacing: Size.extraSmall) {
            value
                .font(.manropeBold(Font.heading))
                .foregroundStyle(Color.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.manropeRegular(Font.label))
                .foregroundStyle(Color.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func counter(_ value: Double, format: @escaping (Double) -> String) -> some View {
        CountingText(value: value, format: format)
            .animation(.linear(duration: 0.3), value: value)
    }
    
    // MARK: Helpers

    private func meters(_ path: [CLLocationCoordinate2D]) -> CLLocationDistance {
        zip(path, path.dropFirst()).reduce(0) {
            $0 + MKMapPoint($1.0).distance(to: MKMapPoint($1.1))
        }
    }

    private func timeText(_ seconds: Int) -> String {
        let time = Duration.seconds(seconds)
        return seconds < 3600
            ? time.formatted(.time(pattern: .minuteSecond))
            : time.formatted(.time(pattern: .hourMinuteSecond))
    }

    private func distanceText(_ meters: CLLocationDistance) -> String {
        Measurement(value: meters, unit: UnitLength.meters)
            .formatted(.measurement(width: .abbreviated, usage: .road))
    }

    private func load() async {
        guard let id = trip.id else {
            return
        }
        points = (try? await UserDatabase.shared.fetchTripPoints(tripId: id)) ?? []
        logs = (try? await UserDatabase.shared.fetchTripLogs(tripId: id)) ?? []
    }
}
