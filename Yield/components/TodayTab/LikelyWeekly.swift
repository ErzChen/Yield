import SwiftUI

struct LikelyWeekly: View {
    @Environment(LocationManager.self) private var location

    @State private var items: [LikelySpecies] = []
    @State private var isLoading = true
    @State private var selectedDomain = "fungi"
    
    private var visibleItems: [LikelySpecies] {
        Array(items.filter { $0.species.domain == selectedDomain }.prefix(3))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Size.small) {
            Text("Likely this week")
                .font(.besleyMedium(Font.heading))
                .foregroundStyle(Color.textPrimary)
            
            DomainPicker(selection: $selectedDomain)
            
            if location.coordinate == nil {
                Text("Waiting for your location")
                    .font(.manropeRegular(Font.bodySmall))
                    .foregroundStyle(Color.textSecondary)
            } else if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: Size.conditionsMinHeight)
            } else if visibleItems.isEmpty {
                Text("Not enough sightings near you for this week")
                    .font(.manropeRegular(Font.bodySmall))
                    .foregroundStyle(Color.textSecondary)
            } else {
                ForEach(visibleItems) {
                    item in

                    NavigationLink {
                        SpeciesDetailView(species: item.species)
                    } label: {
                        row(item)
                    }
                    .fadeIn()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task(id: location.coordinate.map { cellId($0) } ?? "none") {
            await load()
        }
    }

    // MARK: Content
    
    private func row(_ item: LikelySpecies) -> some View {
        let domain = domains.first { $0.id == item.species.domain }?.title ?? ""

        return HStack(spacing: Size.medium) {
            SpeciesPhoto(speciesId: item.species.id, urlString: item.species.url)
                .frame(width: Size.speciesThumb, height: Size.speciesThumb)
                .clipShape(RoundedRectangle(cornerRadius: Radius.tile))
            VStack(alignment: .leading, spacing: 0) {
                Text(item.species.common_name)
                    .font(.besleyMedium(Font.body))
                    .foregroundStyle(Color.textPrimary)
                    .lineLimit(1)
                Text("\(domain) · \(item.timing)")
                    .font(.manropeRegular(Font.label))
                    .foregroundStyle(Color.textSecondary)
                    .lineLimit(1)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: Size.iconInline))
                .foregroundStyle(Color.textSecondary)
        }
        .padding(Size.small)
        .bordered(.surface, Radius.card)
    }

    // MARK: Helpers

    private func load() async {
        guard let coordinate = location.coordinate else {
            return
        }
        isLoading = true

        let loaded = await SpeciesDatabase.shared.fetchLikely(coordinate)

        guard !Task.isCancelled else {
            return
        }
        items = loaded
        isLoading = false
    }
}
