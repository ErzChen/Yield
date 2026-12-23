import SwiftUI

struct InsightsTab: View {
    @Environment(SpotStore.self) private var store
    
    @State private var visibleSpots = 3
    
    var body: some View {
        let rankedSpots = store.spots.sorted {
            first, second in

            let a = bestScore(first)
            let b = bestScore(second)
            return a != b ? a > b : first.name < second.name
        }

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Size.large) {
                    Text("Insights")
                        .font(.besleyBold(Font.title))
                        .foregroundStyle(Color.textPrimary)

                    if rankedSpots.isEmpty {
                        Text("Pin a spot and log a few visits to see insights here")
                            .font(.manropeRegular(Font.body))
                            .foregroundStyle(Color.textSecondary)
                    } else {
                        VStack(alignment: .leading, spacing: Size.small) {
                            Text("Best spots")
                                .font(.besleyMedium(Font.heading))
                                .foregroundStyle(Color.textPrimary)
                            ForEach(rankedSpots.prefix(visibleSpots)) {
                                spot in

                                NavigationLink {
                                    SpotPage(spot: spot)
                                } label: {
                                    SpotsRow(spot: spot)
                                }
                                .transition(.listRow)
                            }
                            ShowMoreButtons(
                                visible: $visibleSpots,
                                total: rankedSpots.count,
                                step: 3
                            )
                        }
                        .cardStyle()

                        SeasonHeatmapCard()
                        AlmanacCard()
                        FindsByMonthCard()
                    }
                }
                .padding(Size.pagePadding)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.hidden)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.background)
            .toolbar(.hidden, for: .navigationBar)
            .task(id: store.spots.map(\.id)) {
                for spot in store.spots {
                    await store.loadPhenology(for: spot)
                }
            }
        }
    }
    
    private func bestScore(_ spot: Spot) -> Double {
        store.reliabilities(for: spot)
            .first { $0.reliability.hasEnoughData }?
            .reliability.score ?? -1
    }
}
