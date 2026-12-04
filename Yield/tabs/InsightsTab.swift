import SwiftUI

struct InsightsTab: View {
    @Environment(SpotStore.self) private var store
    
    var body: some View {
        let rankedSpots = store.spots.sorted {
            first, second in
            
            let a = bestScore(first)
            let b = bestScore(second)
            return a != b ? a > b : first.name < second.name
        }
        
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
                        ForEach(rankedSpots) {
                            spot in
                            
                            SpotsRow(spot: spot)
                        }
                    }
                    .cardStyle()
                    
                    FindsByMonthCard()
                }
            }
            .padding(Size.pagePadding)
        }
        .scrollIndicators(.hidden)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: store.spots.map(\.id)) {
            for spot in store.spots {
                await store.loadPhenology(for: spot)
            }
        }
    }
    
    private func bestScore(_ spot: Spot) -> Double {
        store.reliabilities(for: spot)
            .first { $0.reliability.hasEnoughData }?
            .reliability.score ?? -1
    }
}
