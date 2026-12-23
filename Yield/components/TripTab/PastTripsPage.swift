import SwiftUI

struct PastTripsPage: View {
    @State private var trips: [Trip] = []
    @State private var loaded = false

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
        .task {
            trips = (try? await UserDatabase.shared.fetchPastTrips()) ?? []
            loaded = true
        }
    }
}
