import SwiftUI

struct SpeciesPickerPage: View {
    @Environment(LocationManager.self) private var location
    @Environment(\.dismiss) private var dismiss

    @State private var query = ""
    @State private var results: [SpeciesSummary] = []
    
    let onPick: (SpeciesSummary) -> Void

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
            header
            searchBar
            ScrollView {
                VStack(spacing: Size.small) {
                    ForEach(results) {
                        species in
                        
                        Button {
                            onPick(species)
                            dismiss()
                        } label: {
                            SpeciesRowCard(species: species)
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .padding(.horizontal, Size.pagePadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.background)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            DismissButton()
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
    
    // MARK: Content

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Add species")
                .font(.besleyMedium(Font.title))
                .foregroundStyle(Color.textPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var searchBar: some View {
        HStack(spacing: Size.small) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: Size.iconInline))
                .foregroundStyle(Color.textSecondary)
            
            TextField("Search species", text: $query)
                .font(.manropeRegular(Font.body))
                .foregroundStyle(Color.textPrimary)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: Size.iconInline))
                        .foregroundStyle(Color.textSecondary)
                }
            }
        }
        .padding(Size.medium)
        .bordered(.surface, Radius.tile)
    }
}
