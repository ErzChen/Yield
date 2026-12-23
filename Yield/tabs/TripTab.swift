import SwiftUI
import MapKit

struct TripTab: View {
    @Environment(LocationManager.self) private var location
    @Environment(SpotStore.self) private var store
    
    @State private var isConfirmingEnd = false
    @State private var isFollowing = true
    @State private var finishedTrip: Trip?

    private var route: [CLLocationCoordinate2D] {
        store.tripPoints.map {
            CLLocationCoordinate2D(
                latitude: $0.latitude,
                longitude: $0.longitude
            )
        }
    }
    
    private var distanceText: String {
        var meters: CLLocationDistance = 0
        for (a, b) in zip(route, route.dropFirst()) {
            let locationA = CLLocation(
                latitude: a.latitude,
                longitude: a.longitude
            )
            let locationB = CLLocation(
                latitude: b.latitude,
                longitude: b.longitude
            )
            meters += locationA.distance(from: locationB)
        }
        return Measurement(
            value: meters,
            unit: UnitLength.meters
        ).formatted(.measurement(
            width: .abbreviated,
            usage: .road
        ))
    }
    
    private var findCount: Int {
        store.tripLogs.reduce(0) { $0 + ($1.speciesName != nil ? $1.amount : 0) }
    }
    
    private var spotCount: Int {
        Set(store.tripLogs.map { $0.spotId }).count
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: Size.large) {
                Text("Trip")
                    .font(.besleyBold(Font.title))
                    .foregroundStyle(Color.textPrimary)
                
                map
                
                if let trip = store.activeTrip {
                    HStack {
                        stat("Time", Text(trip.startedAt, style: .timer))
                        stat("Distance", Text(distanceText))
                        stat("Spots", Text("\(spotCount)"))
                        stat("Finds", Text("\(findCount)"))
                    }
                    .cardStyle()
                    
                    CustomButton("End trip", color: Color.failure) {
                        isConfirmingEnd = true
                    }
                } else {
                    Text("Record your route and everything you log along the way")
                        .font(.manropeRegular(Font.body))
                        .foregroundStyle(Color.textSecondary)
                    CustomButton("Start trip", action: start)
                    NavigationLink {
                        PastTripsPage()
                    } label: {
                        Text("Past trips")
                            .font(.manropeBold(Font.body))
                            .foregroundStyle(Color.accent)
                            .frame(maxWidth: .infinity, minHeight: Size.tapTarget)
                            .contentShape(Rectangle())
                    }
                }
            }
            .padding(Size.pagePadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color.background)
            .overlay {
                if isConfirmingEnd {
                    endPopup
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $finishedTrip) {
                trip in

                TripSummaryPage(trip: trip)
            }
        }
    }
    
    // MARK: Content

    private var map: some View {
        CustomMap(
            start: location.coordinate,
            route: route,
            isFollowing: $isFollowing
        )
        .clipShape(RoundedRectangle(cornerRadius: Radius.card))
        .overlay(alignment: .bottomTrailing) {
            Button {
                isFollowing = true
            } label: {
                Image(systemName: isFollowing ? "location.fill" : "location")
                    .font(.system(size: Size.iconNav))
                    .foregroundStyle(Color.accent)
                    .frame(width: Size.tapTarget, height: Size.tapTarget)
                    .background(Color.surface, in: Circle())
                    .appShadow()
            }
            .padding(Size.medium)
        }
    }

    private var endPopup: some View {
        PopupModal(onCancel: { isConfirmingEnd = false }) {
            close in
            
            Text("End this trip?")
                .font(.besleyMedium(Font.subtitle))
                .foregroundStyle(Color.textPrimary)
            HStack(spacing: Size.small) {
                CustomButton("Keep going", color: Color.textPrimary) {
                    close { isConfirmingEnd = false }
                }
                CustomButton("End trip", color: Color.failure) {
                    close {
                        isConfirmingEnd = false
                        end()
                    }
                }
            }
        }
    }

    private func stat(_ label: String, _ value: Text) -> some View {
        VStack(spacing: Size.extraSmall) {
            value
                .font(.manropeBold(Font.heading))
                .monospacedDigit()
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
    
    private func start() {
        Task {
            await store.startTrip()
        }
    }
    
    private func end() {
        Task {
            finishedTrip = await store.endTrip()
        }
    }
}
