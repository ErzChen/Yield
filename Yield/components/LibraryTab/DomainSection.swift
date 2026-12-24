import SwiftUI

struct DomainSection: View {
    @Environment(SpotStore.self) private var store
    @Environment(LocationManager.self) private var location

    @State private var totals: [String: Int] = [:]
    @State private var inSeason: [String: Int] = [:]
    
    let onClick: (_ domain: Domain) -> Void
    
    var body: some View {
        Text("Browse by domain")
            .font(.besleyMedium(Font.heading))
            .foregroundStyle(Color.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
        
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: Size.small),
                GridItem(.flexible(), spacing: Size.small)
            ],
            spacing: Size.small
        ) {
            ForEach(domains) {
                domain in
                
                domainCard(domain)
            }
        }
        .task(id: location.coordinate.map { cellId($0) } ?? "none") {
            totals = await SpeciesDatabase.shared.speciesCounts()

            if let coordinate = location.coordinate {
                let likely = await SpeciesDatabase.shared.fetchLikely(coordinate)
                inSeason = Dictionary(grouping: likely, by: \.species.domain)
                    .mapValues(\.count)
            }
        }
        
        Text("All species")
            .font(.besleyMedium(Font.heading))
            .foregroundStyle(Color.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    // MARK: Content
    
    private func domainCard(_ domain: Domain) -> some View {
        return Button {
            onClick(domain)
        } label: {
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: Size.domainHeight)
                .background {
                    Image(domain.image)
                        .resizable()
                        .scaledToFill()
                }
                .overlay {
                    LinearGradient(
                        colors: [.clear, Color.overlayStrong],
                        startPoint: .center,
                        endPoint: .bottom
                    )
                }
                .overlay(alignment: .bottomLeading) {
                    VStack(alignment: .leading) {
                        Text(domain.title)
                            .font(.besleyBold(Font.title))
                        if let count = inSeason[domain.id] {
                            Text("\(count) in season")
                                .font(.manropeBold(Font.label))
                        }
                        if let total = totals[domain.id] {
                            Text(countLine(total, domain.id))
                                .font(.manropeRegular(Font.label))
                        }
                    }
                    .foregroundStyle(Color.onImage)
                    .padding(Size.medium)
                }
                .bordered(.clear, Radius.card)
        }
    }
    
    private func countLine(_ total: Int, _ domainId: String) -> String {
        let logged = Set(store.finds.filter { $0.speciesDomain == domainId }.map(\.speciesId)).count
        let species = "\(total.formatted()) species"
        return logged > 0 ? "\(species), \(logged) logged" : species
    }
}
