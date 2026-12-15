import SwiftUI

struct DraftFind: Identifiable {
    let id = UUID()
    let species: SpeciesSummary
    var amount: Int
}

struct FindRow: View {
    @Binding var find: DraftFind
    let onRemove: () -> Void

    var body: some View {
        VStack(spacing: Size.small) {
            HStack(spacing: Size.medium) {
                SpeciesPhoto(speciesId: find.species.id, urlString: find.species.url)
                    .frame(width: Size.speciesThumb, height: Size.speciesThumb)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.tile))
                VStack(alignment: .leading, spacing: 2) {
                    Text(find.species.common_name)
                        .font(.besleyMedium(Font.body))
                        .foregroundStyle(Color.textPrimary)
                        .lineLimit(1)
                    Text(find.species.sci_name)
                        .font(.manropeRegular(Font.label))
                        .italic()
                        .foregroundStyle(Color.textSecondary)
                        .lineLimit(1)
                }
                Spacer()
                Button(action: onRemove) {
                    Image(systemName: "xmark")
                        .font(.system(size: Size.iconInline, weight: .semibold))
                        .foregroundStyle(Color.textSecondary)
                        .frame(width: Size.tapTarget, height: Size.tapTarget)
                        .contentShape(Rectangle())
                }
            }

            HStack {
                Text("Amount")
                    .font(.manropeRegular(Font.body))
                    .foregroundStyle(Color.textSecondary)
                Spacer()
                AmountStepper(amount: $find.amount)
            }
        }
        .padding(Size.small)
        .bordered(.surface, Radius.card)
    }
}

struct EntryTab: View {
    @Environment(SpotStore.self) private var store
    @Environment(LocationManager.self) private var location
    @Environment(BannerCenter.self) private var banners
    
    @State private var hasFoundSpecies: Bool = true
    @State private var selectedSpot: Spot?
    @State private var date: Date = .now
    @State private var domains: Set<String> = Set()
    @State private var finds: [DraftFind] = []
    @State private var pickingSpecies = false
    @State private var isSaving = false
    
    private var sortedSpots: [Spot] {
        guard let coordinate = location.coordinate else {
            return store.spots
        }
        
        return nearestSpots(store.spots, to: coordinate, limit: store.spots.count)
    }
    
    private var canSave: Bool {
        guard selectedSpot != nil, !isSaving else {
            return false
        }
        return hasFoundSpecies ? !finds.isEmpty : !domains.isEmpty
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Size.large) {
                    Text("Entry")
                        .font(.besleyBold(Font.title))
                        .foregroundStyle(Color.textPrimary)
                    if store.spots.isEmpty {
                        Text("Pin a spot on the map first")
                            .font(.manropeRegular(Font.bodySmall))
                            .foregroundStyle(Color.textSecondary)
                    } else {
                        SpotPicker(spots: sortedSpots, selection: $selectedSpot)
                            .zIndex(1)
                        HStack(spacing: Size.small) {
                            modeButton("Found something", true)
                            modeButton("Checked, nothing", false)
                        }
                        
                        HStack {
                            Text("Date")
                                .font(.manropeRegular(Font.body))
                                .foregroundStyle(Color.textSecondary)
                            Spacer()
                            DatePicker(
                                "",
                                selection: $date,
                                in: ...Date.now,
                                displayedComponents: .date
                            )
                            .labelsHidden()
                        }
                        .padding(Size.medium)
                        .bordered(.surface, Radius.card)
                        
                        if hasFoundSpecies {
                            VStack(alignment: .leading, spacing: Size.small) {
                                Text("Finds")
                                    .font(.besleyMedium(Font.heading))
                                    .foregroundStyle(Color.textPrimary)
                                
                                if finds.isEmpty {
                                    Text("Add the species you found")
                                        .font(.manropeRegular(Font.bodySmall))
                                        .foregroundStyle(Color.textSecondary)
                                }
                                
                                ForEach($finds) {
                                    $find in
                                    
                                    FindRow(find: $find, onRemove: {
                                        finds.removeAll(where: { $0.id == find.id })
                                    })
                                }
                                Button {
                                    pickingSpecies = true
                                } label: {
                                    Text("Add species")
                                        .font(.manropeBold(Font.body))
                                        .foregroundStyle(Color.surface)
                                        .frame(maxWidth: .infinity)
                                        .padding(Size.medium)
                                        .background {
                                            RoundedRectangle(cornerRadius: Radius.tile)
                                                .fill(Color.accent)
                                        }
                                }
                            }
                        } else {
                            Text("What were you looking for?")
                                .font(.manropeRegular(Font.body))
                                .foregroundStyle(Color.textSecondary)
                            DomainChips(selected: $domains)
                        }
                        
                        Button(action: save) {
                            Text("Save visit")
                                .font(.manropeBold(Font.body))
                                .foregroundStyle(Color.surface)
                                .frame(maxWidth: .infinity)
                                .padding(Size.medium)
                                .background {
                                    RoundedRectangle(cornerRadius: Radius.tile)
                                        .fill(Color.accent)
                                }
                        }
                        .disabled(!canSave)
                        .opacity(canSave ? 1 : 0.4)
                    }
                }
                .padding(Size.pagePadding)
            }
            .scrollIndicators(.hidden)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color.background)
            .onAppear {
                if selectedSpot == nil {
                    selectedSpot = sortedSpots.first
                }
            }
            .onChange(of: store.spots.count) {
                if selectedSpot == nil {
                    selectedSpot = sortedSpots.first
                }
            }
            .navigationDestination(isPresented: $pickingSpecies) {
                SpeciesPickerPage {
                    species in
                    
                    if let index = finds.firstIndex(where: { $0.species.id == species.id }) {
                        finds[index].amount += 1
                    } else {
                        finds.append(DraftFind(species: species, amount: 1))
                    }
                }
            }
        }
    }
    
    // MARK: Helpers
    
    private func reset() {
        finds = []
        domains = []
        hasFoundSpecies = true
        date = .now
    }
    
    private func save() {
        guard let spot = selectedSpot else {
            return
        }

        let domainSet: Set<String> = hasFoundSpecies ? Set(finds.map(\.species.domain)) : domains
        let newFinds: [NewFind] = hasFoundSpecies ? finds.map {
            NewFind(
                speciesId: $0.species.id,
                speciesName: $0.species.common_name,
                speciesDomain: $0.species.domain,
                amount: $0.amount
            )
        } : []
        let savedDate = date
        
        isSaving = true
        Task {
            let saved = await store.addVisit(
                to: spot,
                domains: domainSet.sorted().joined(separator: ","),
                date: savedDate,
                finds: newFinds
            )
            banners.show(saved ? "Visit saved" : "Save failed", style: saved ? BannerStyle.success : BannerStyle.failure)
            isSaving = false
            if saved {
                reset()
            }
        }
    }
    
    private func modeButton(_ title: String, _ isFound: Bool) -> some View {
        let isSelected = hasFoundSpecies == isFound

        return Button {
            hasFoundSpecies = isFound
        } label: {
            Text(title)
                .font(.manropeMedium(Font.bodySmall))
                .foregroundStyle(isSelected ? Color.surface : Color.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: Size.tapTarget)
                .bordered(isSelected ? .accent : .background, Radius.tile)
        }
    }
}
