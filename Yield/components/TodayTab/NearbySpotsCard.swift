import SwiftUI

struct SpotsRow: View {
    @Environment(SpotStore.self) private var store
    
    let spot: Spot
    
    var body: some View {
        let best = store.reliabilities(for: spot).first {
            $0.reliability.hasEnoughData
        }
        
        HStack(spacing: Size.medium) {
            VStack(alignment: .leading, spacing: 0) {
                Text(spot.name)
                    .font(.besleyMedium(Font.body))
                    .foregroundStyle(Color.textPrimary)
                    .lineLimit(1)
                Text(best?.name ?? "No reliable species yet")
                    .font(.manropeRegular(Font.label))
                    .foregroundStyle(Color.textSecondary)
                    .lineLimit(1)
            }
            
            Spacer()
            
            if let best {
                ScoreRing(score: best.reliability.score, range: best.reliability.interval)
            }
        }
        .padding(Size.small)
        .bordered(.background, Radius.tile)
    }
}

struct NearbySpotsCard: View {
    @Environment(LocationManager.self) private var location
    @Environment(SpotStore.self) private var store
    
    var body: some View {
        let spots = location.coordinate.map {
            store.nearby($0)
        } ?? []
        
        if !spots.isEmpty {
            VStack(alignment: .leading, spacing: Size.small) {
                Text("Nearby spots")
                    .font(.besleyMedium(Font.heading))
                    .foregroundStyle(Color.textPrimary)
                ForEach(spots) {
                    spot in

                    NavigationLink {
                        SpotPage(spot: spot)
                    } label: {
                        SpotsRow(spot: spot)
                    }
                }
            }
            .cardStyle()
            .task(id: spots.map(\.id)) {
                for spot in spots {
                    await store.loadPhenology(for: spot)
                }
            }
        }
    }
}
