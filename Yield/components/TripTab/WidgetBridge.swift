import ActivityKit
import CoreLocation

private var lastSync: Task<Void, Never>?

extension SpotStore {
    func syncLiveActivity() {
        guard isLoaded else {
            return
        }

        let trip = activeTrip
        var state = TripAttributes.ContentState(
            meters: 0,
            spots: 0,
            finds: 0,
            units: Units.current
        )

        if let trip {
            let meters = pathMeters(tripPoints.map {
                CLLocationCoordinate2D(
                    latitude: $0.latitude,
                    longitude: $0.longitude
                )
            })
            state.meters = (meters / 10).rounded() * 10
            state.spots = spotIds(createdFrom: trip.startedAt, to: .now)
                .union(tripLogs.map(\.spotId)).count
            state.finds = tripLogs.reduce(0) { $0 + ($1.speciesName != nil ? $1.amount : 0) }
        }

        let tripId = trip?.id
        let startedAt = trip?.startedAt ?? .now
        let previous = lastSync

        lastSync = Task {
            await previous?.value
            await TripActivity.apply(
                tripId: tripId,
                startedAt: startedAt,
                state: state
            )
        }
    }
}

nonisolated enum TripActivity {
    @concurrent
    static func apply(
        tripId: Int64?,
        startedAt: Date,
        state: TripAttributes.ContentState
    ) async {
        for activity in Activity<TripAttributes>.activities
        where activity.attributes.tripId != tripId {
            await activity.end(nil, dismissalPolicy: .immediate)
        }

        guard let tripId else {
            return
        }
        let content = ActivityContent(state: state, staleDate: nil)

        if let current = Activity<TripAttributes>.activities.first(where: { $0.attributes.tripId == tripId }) {
            if current.content.state != state {
                await current.update(content)
            }
        } else {
            do {
                _ = try Activity<TripAttributes>.request(
                    attributes: TripAttributes(tripId: tripId, startedAt: startedAt),
                    content: content
                )
            } catch {
                print("Live Activity error:", error)
            }
        }
    }
}
