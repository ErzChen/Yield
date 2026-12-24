import SwiftUI
import CoreLocation

func pastFindYears(
    finds: [Find],
    spotIds: Set<Int64>,
    today: Date = .now
) -> [(speciesId: Int, years: Int)] {
    let calendar = Calendar.current
    let now = dayOfYear(today)
    let cutoff = calendar.date(
        byAdding: .day,
        value: -30,
        to: today
    ) ?? today

    let matches = finds.filter { find in
        let gap = abs(dayOfYear(find.day) - now)
        return spotIds.contains(find.spotId)
            && find.day < cutoff
            && min(gap, 365 - gap) <= 7
    }

    return Dictionary(grouping: matches, by: \.speciesId)
        .map { speciesId, group in
            let years = Set(group.map { calendar.component(.year, from: $0.day) })
            return (speciesId: speciesId, years: years.count)
        }
        .sorted {
            $0.years != $1.years ? $0.years > $1.years : $0.speciesId < $1.speciesId
        }
}

struct LikelyWeekly: View {
    @Environment(LocationManager.self) private var location
    @Environment(SpotStore.self) private var store
    
    @State private var history: [LikelySpecies] = []
    @State private var items: [LikelySpecies] = []
    @State private var isLoading = true
    @State private var selectedDomain = "fungi"
    
    private let nearbyMeters: CLLocationDistance = 25_000
    private var visibleItems: [LikelySpecies] {
        let mine = history.filter { $0.species.domain == selectedDomain }
        let mineIds = Set(mine.map(\.id))
        let area = items.filter {
            $0.species.domain == selectedDomain && !mineIds.contains($0.id)
        }
        return Array((mine + area).prefix(3))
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
        .task(id: "\(store.finds.count)-\(location.coordinate.map { cellId($0) } ?? "none")") {
            await loadHistory()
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
                Text(item.years > 0
                     ? "Found nearby in \(item.years) \(item.years == 1 ? "year" : "years")"
                     : "\(item.timing)"
                )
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
    
    private func loadHistory() async {
        guard let coordinate = location.coordinate else {
            return
        }
        let here = CLLocation(
            latitude: coordinate.latitude,
            longitude: coordinate.longitude
        )
        let spotIds = Set(store.spots.filter {
            here.distance(from: CLLocation(
                latitude: $0.latitude,
                longitude: $0.longitude
            )) <= nearbyMeters
        }.compactMap(\.id))

        var loaded: [LikelySpecies] = []
        for past in pastFindYears(finds: store.finds, spotIds: spotIds) {
            if let species = await SpeciesDatabase.shared.summary(past.speciesId) {
                loaded.append(LikelySpecies(
                    species: species,
                    phenology: 0,
                    score: 0,
                    years: past.years
                ))
            }
        }
        history = loaded
    }
}
