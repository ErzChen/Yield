import SwiftUI

struct SpeciesSearchList: View {
    @Environment(LocationManager.self) private var location

    @State private var query = ""
    @State private var results: [SpeciesSummary] = []

    var bottomPadding: CGFloat = 0
    let onTap: (SpeciesSummary) -> Void

    private var isSearching: Bool {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var localCells: [String]? {
        guard !isSearching, let coord = location.coordinate else {
            return nil
        }
        return cellIds(coord, SpeciesDatabase.maxRadius)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Size.medium) {
            SearchBar(prompt: "Search species", text: $query)
            ScrollView {
                VStack(spacing: Size.small) {
                    ForEach(results) {
                        species in

                        Button {
                            onTap(species)
                        } label: {
                            SpeciesRowCard(species: species)
                        }
                    }
                }
                .padding(.bottom, bottomPadding)
            }
            .scrollIndicators(.hidden)
        }
        .task(id: query) {
            if isSearching {
                try? await Task.sleep(for: .milliseconds(200))
                guard !Task.isCancelled else {
                    return
                }
            }
            let page = await SpeciesDatabase.shared.search(query, nil, 30, 0, localCells)
            guard !Task.isCancelled else {
                return
            }
            results = page
        }
    }
}
