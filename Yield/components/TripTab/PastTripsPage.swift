import SwiftUI

struct PastTripsPage: View {
    @State private var trips: [Trip] = []
    @State private var loaded = false
    @State private var toDelete: Trip?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Size.small) {
                Text("Past trips")
                    .font(.besleyMedium(Font.title))
                    .foregroundStyle(Color.textPrimary)

                if loaded && trips.isEmpty {
                    Text("Finished trips show up here")
                        .font(.manropeRegular(Font.body))
                        .foregroundStyle(Color.textSecondary)
                }

                ForEach(trips) {
                    trip in

                    HStack {
                        NavigationLink {
                            TripSummaryPage(trip: trip)
                        } label: {
                            HStack {
                                Text(trip.startedAt.formatted(date: .abbreviated, time: .shortened))
                                    .font(.besleyMedium(Font.body))
                                    .foregroundStyle(Color.textPrimary)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: Size.iconInline))
                                    .foregroundStyle(Color.textSecondary)
                            }
                            .cardStyle()
                        }
                        Button { toDelete = trip } label: {
                            Image(systemName: "trash")
                                .foregroundStyle(Color.failure)
                                .frame(width: Size.tapTarget, height: Size.tapTarget)
                        }
                    }
                }
            }
            .padding(.horizontal, Size.pagePadding)
            .padding(.bottom, Size.pagePadding)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .background(Color.background)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            DismissButton()
        }
        .confirmationDialog(
            "Delete this trip? Your finds are kept",
            isPresented: Binding(
                get: { toDelete != nil },
                set: { if !$0 { toDelete = nil } }
            ),
            titleVisibility: .visible,
            presenting: toDelete
        ) {
            trip in
            
            Button("Delete trip", role: .destructive) {
                Task {
                    if
                        let id = trip.id,
                        (try? await UserDatabase.shared.deleteTrip(id)) != nil
                    {
                        trips.removeAll { $0.id == id }
                    }
                }
            }
        }
        .task {
            trips = (try? await UserDatabase.shared.fetchPastTrips()) ?? []
            loaded = true
        }
    }
}
