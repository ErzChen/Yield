import SwiftUI
import MapKit

struct TripSummaryPage: View {
    @State private var route: [CLLocationCoordinate2D] = []
    @State private var logs: [TripLog] = []
    @State private var animationStart = Date.now
    @State private var run = 0
    
    let trip: Trip
    
    private let animationDuration = 1.0
    private var duration: String {
        let end = trip.endedAt ?? trip.startedAt
        let seconds = max(Int(end.timeIntervalSince(trip.startedAt)), 0)
        let time = Duration.seconds(seconds)
        return seconds < 3600
            ? time.formatted(.time(pattern: .minuteSecond))
            : time.formatted(.time(pattern: .hourMinuteSecond))
    }

    private var distance: String {
        var meters: CLLocationDistance = 0
        for (a, b) in zip(route, route.dropFirst()) {
            meters += CLLocation(
                latitude: a.latitude,
                longitude: a.longitude
            ).distance(from: CLLocation(
                latitude: b.latitude,
                longitude: b.longitude
            ))
        }
        return Measurement(
            value: meters,
            unit: UnitLength.meters
        ).formatted(.measurement(
            width: .abbreviated,
            usage: .road
        ))
    }
    
    private func traced(at progress: Double) -> [CLLocationCoordinate2D] {
        guard route.count > 1, progress > 0 else {
            return []
        }

        let lengths = zip(route, route.dropFirst()).map {
            MKMapPoint($0).distance(to: MKMapPoint($1))
        }

        var remaining = lengths.reduce(0, +) * min(progress, 1)
        var result = [route[0]]

        for (index, length) in lengths.enumerated() {
            let a = route[index]
            let b = route[index + 1]

            if length == 0 {
                result.append(b)
                continue
            }

            if remaining >= length {
                result.append(b)
                remaining -= length
            } else {
                let t = remaining / length

                result.append(CLLocationCoordinate2D(
                    latitude: a.latitude + (b.latitude - a.latitude) * t,
                    longitude: a.longitude + (b.longitude - a.longitude) * t
                ))

                break
            }
        }

        return result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Size.large) {
            Text(trip.startedAt.formatted(date: .abbreviated, time: .shortened))
                .font(.besleyMedium(Font.title))
                .foregroundStyle(Color.textPrimary)

            
            TimelineView(.animation(
                minimumInterval: 1.0 / 60.0,
                paused: route.count < 2
            )) { timeline in

                let elapsed = timeline.date.timeIntervalSince(animationStart)
                let progress = min(elapsed / animationDuration, 1)

                TripRouteMap(
                    route: route,
                    progress: progress
                )
                .clipShape(RoundedRectangle(cornerRadius: Radius.card))
            }
            
            HStack {
                stat("Time", duration)
                stat("Distance", distance)
                stat("Spots", "\(Set(logs.map(\.spotId)).count)")
                stat("Finds", "\(logs.reduce(0) { $0 + $1.amount })")
            }
            .cardStyle()

            CustomButton("Replay") {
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
        }
    }
    
    // MARK: Content
    
    private func stat(_ label: String, _ value: String) -> some View {
        VStack(spacing: Size.extraSmall) {
            Text(value)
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
    
    // MARK: Helpers
    
    private func load() async {
        guard let id = trip.id else {
            return
        }

        let points = (try? await UserDatabase.shared.fetchTripPoints(tripId: id)) ?? []

        logs = (try? await UserDatabase.shared.fetchTripLogs(tripId: id)) ?? []

        route = points.map {
            CLLocationCoordinate2D(
                latitude: $0.latitude,
                longitude: $0.longitude
            )
        }
    }
}
