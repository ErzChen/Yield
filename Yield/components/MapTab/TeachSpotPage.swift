import SwiftUI
import CoreLocation

struct NearbySpeciesRow: View {
    let item: NearbySpecies
    
    var body: some View {
        HStack(spacing: Size.medium) {
            SpeciesPhoto(speciesId: item.species.id, urlString: item.species.url)
                .frame(width: Size.speciesThumb, height: Size.speciesThumb)
                .clipShape(RoundedRectangle(cornerRadius: Radius.tile))
            VStack(alignment: .leading, spacing: 0) {
                Text(item.species.common_name)
                    .font(.besleyMedium(Font.body))
                    .foregroundStyle(Color.textPrimary)
                    .lineLimit(1)
                Text(item.species.sci_name)
                    .font(.manropeRegular(Font.label))
                    .italic()
                    .foregroundStyle(Color.textSecondary)
                    .lineLimit(1)
            }
            Spacer()
            VStack(alignment: .leading, spacing: Size.small) {
                Text(item.tier.rawValue)
                    .font(.manropeMedium(Font.label))
                    .foregroundStyle(Color.textSecondary)
                    .fixedSize()
                DaysBar(
                    found: Int((item.relative * 100).rounded()),
                    total: 100,
                    tint: item.tier.color
                )
                .frame(width: Size.barWidth)
            }
        }
        .padding(Size.small)
        .frame(maxWidth: .infinity, alignment: .leading)
        .bordered(.surface, Radius.card)
    }
}

struct TeachSpotPage: View {
    let name: String
    let coordinate: CLLocationCoordinate2D
    var isSaving = false
    var onSave: (() -> Void)? = nil

    @State private var nearby: [NearbySpecies] = []
    @State private var loaded = false
    @State private var selectedDomain: Domain?
    @State private var openedSpecies: SpeciesSummary?
    
    private var visibleDomains: [Domain] {
        selectedDomain.map { [$0] } ?? domains
    }
    private var limit: Int {
        selectedDomain == nil ? 3 : 15
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Size.large) {
                header
                if !loaded {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: Size.chart)
                } else if nearby.isEmpty {
                    Text("Not enough sightings nearby yet")
                        .font(.manropeRegular(Font.body))
                        .foregroundStyle(Color.textSecondary)
                } else {
                    DomainPicker(selection: $selectedDomain)
                    
                    VStack(alignment: .leading, spacing: Size.extraExtraLarge) {
                        ForEach(visibleDomains) {
                            domain in
                            
                            list(domain)
                        }
                    }
                }
            }
            .padding(.horizontal, Size.pagePadding)
            .padding(.bottom, Size.pagePadding)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.background)
        .navigationBarBackButtonHidden(true)
        .safeAreaInset(edge: .bottom) {
            if let onSave {
                Button(action: onSave) {
                    Text("Pin spot")
                        .font(.manropeBold(Font.body))
                        .foregroundStyle(Color.surface)
                        .frame(maxWidth: .infinity)
                        .padding(Size.medium)
                        .background {
                            RoundedRectangle(cornerRadius: Radius.tile)
                                .fill(Color.accent)
                        }
                }
                .disabled(isSaving)
                .opacity(isSaving ? 0.4 : 1)
                .padding(.horizontal, Size.pagePadding)
                .padding(.bottom, Size.pagePadding)
                .background(Color.background)
            }
        }
        .navigationDestination(item: $openedSpecies) {
            species in

            SpeciesDetailView(species: species)
        }
        .toolbar {
            DismissButton()
        }
        .task(id: "\(coordinate.latitude),\(coordinate.longitude)") {
            nearby = await SpeciesDatabase.shared.fetchCommon(at: coordinate)
            loaded = true
        }
    }
    
    var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Teach me this spot")
                .font(.besleyMedium(Font.title))
                .foregroundStyle(Color.textPrimary)
            Text(name.isEmpty ? "New spot" : name)
                .font(.manropeRegular(Font.body))
                .foregroundStyle(Color.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    @ViewBuilder
    private func list(_ domain: Domain) -> some View {
        let items = nearby.filter { $0.species.domain == domain.id }

        if !items.isEmpty {
            VStack(alignment: .leading, spacing: Size.small) {
                Text(domain.title)
                    .font(.besleyMedium(Font.heading))
                    .foregroundStyle(Color.textPrimary)
                ForEach(items.prefix(limit)) {
                    item in

                    Button {
                        openedSpecies = item.species
                    } label: {
                        NearbySpeciesRow(item: item)
                    }
                }
            }
        } else if selectedDomain != nil {
            Text("No \(domain.title.lowercased()) sightings near here yet")
                .font(.manropeRegular(Font.body))
                .foregroundStyle(Color.textSecondary)
        }
    }
}
