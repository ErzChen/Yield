import SwiftUI

struct LikelyRankingCard: View {
    var body: some View {
        NavigationLink {
            LikelyRankingPage()
        } label: {
            HStack(spacing: Size.medium) {
                Image(systemName: "list.number")
                    .font(.system(size: Size.iconFeature))
                    .foregroundStyle(Color.accent)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Expect in \(Date.now.formatted(.dateTime.month(.wide)))")
                        .font(.besleyMedium(Font.heading))
                        .foregroundStyle(Color.textPrimary)
                    Text("Common species for this month")
                        .font(.manropeRegular(Font.bodySmall))
                        .foregroundStyle(Color.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: Size.iconInline))
                    .foregroundStyle(Color.textSecondary)
            }
            .cardStyle()
        }
    }
}

struct LikelyRankingPage: View {
    @Environment(LocationManager.self) private var location

    @State private var items: [LikelySpecies] = []
    @State private var isLoading = true
    @State private var selectedDomain: Domain?
    @State private var visible = 10

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Size.large) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Expect in \(Date.now.formatted(.dateTime.month(.wide)))")
                        .font(.besleyBold(Font.title))
                        .foregroundStyle(Color.textPrimary)
                    note("Based on sightings in your area at this time of year")
                }

                DomainPicker(selection: $selectedDomain)

                if location.coordinate == nil {
                    note("Waiting for your location")
                } else if isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: Size.chart)
                } else if items.isEmpty {
                    note("Not enough sightings near you for this month")
                } else if let domain = selectedDomain {
                    section(domain, limit: visible)
                    ShowMoreButtons(
                        visible: $visible,
                        total: items.filter { $0.species.domain == domain.id }.count,
                        step: 10
                    )
                } else {
                    ForEach(domains) {
                        domain in

                        section(domain, limit: 4)
                    }
                }
            }
            .padding(.horizontal, Size.pagePadding)
            .padding(.bottom, Size.pagePadding)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .background(Color.background)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            DismissButton()
        }
        .onChange(of: selectedDomain) {
            visible = 10
        }
        .task(id: location.coordinate.map { cellId($0) } ?? "none") {
            await load()
        }
    }

    // MARK: Content

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.manropeRegular(Font.bodySmall))
            .foregroundStyle(Color.textSecondary)
    }

    @ViewBuilder
    private func section(_ domain: Domain, limit: Int) -> some View {
        let matches = items.filter { $0.species.domain == domain.id }

        if !matches.isEmpty {
            VStack(alignment: .leading, spacing: Size.small) {
                Text(domain.title)
                    .font(.besleyMedium(Font.heading))
                    .foregroundStyle(Color.textPrimary)

                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: Size.small),
                        GridItem(.flexible(), spacing: Size.small)
                    ],
                    spacing: Size.small
                ) {
                    ForEach(Array(matches.prefix(limit).enumerated()), id: \.element.id) {
                        index, item in

                        NavigationLink {
                            SpeciesDetailView(species: item.species)
                        } label: {
                            SpeciesCard(
                                speciesId: item.species.id,
                                urlString: item.species.url,
                                commonName: item.species.common_name,
                                sciName: item.species.sci_name,
                                rank: index + 1,
                                note: item.timing
                            )
                        }
                        .fadeIn()
                    }
                }
            }
        } else if selectedDomain != nil {
            note("No \(domain.title.lowercased()) likely near you this month")
        }
    }

    // MARK: Helpers

    private func load() async {
        guard let coordinate = location.coordinate else {
            return
        }
        isLoading = true

        let loaded = await SpeciesDatabase.shared.fetchLikely(coordinate, weeksInMonth())

        guard !Task.isCancelled else {
            return
        }
        items = loaded
        isLoading = false
    }
}
