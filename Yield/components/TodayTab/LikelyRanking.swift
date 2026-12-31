import SwiftUI

struct MonthStepper: View {
    @Binding var month: Int

    var body: some View {
        HStack(spacing: Size.small) {
            arrow("chevron.left", label: "Previous month", step: -1)

            Text("Expect in \(Calendar.current.standaloneMonthSymbols[month - 1])")
                .font(.besleyBold(Font.title))
                .foregroundStyle(Color.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .contentTransition(.opacity)

            arrow("chevron.right", label: "Next month", step: 1)
        }
        .animation(.snappy(duration: 0.2), value: month)
        .sensoryFeedback(.selection, trigger: month)
    }

    private func arrow(_ icon: String, label: String, step: Int) -> some View {
        Button {
            month = (month - 1 + step + 12) % 12 + 1
        } label: {
            Image(systemName: icon)
                .font(.system(size: Size.iconInline))
                .foregroundStyle(Color.accent)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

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
                    Text("Expect in \(Demo.now.formatted(.dateTime.month(.wide)))")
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
    @State private var month = Calendar.current.component(.month, from: Demo.now)
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Size.large) {
                VStack(spacing: 0) {
                    MonthStepper(month: $month)
                    Text("Based on sightings in your area for this month")
                        .font(.manropeRegular(Font.bodySmall))
                        .foregroundStyle(Color.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                
                DomainPicker(selection: $selectedDomain)

                if location.coordinate == nil {
                    Text("Waiting for your location")
                        .font(.manropeRegular(Font.bodySmall))
                        .foregroundStyle(Color.textSecondary)
                } else if isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: Size.chart)
                } else if items.isEmpty {
                    Text("Not enough sightings near you for this month")
                        .font(.manropeRegular(Font.bodySmall))
                        .foregroundStyle(Color.textSecondary)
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
        .completes(.expect)
        .scrollIndicators(.hidden)
        .background(Color.background)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            DismissButton()
        }
        .onChange(of: [selectedDomain?.id.description, String(month)]) {
            visible = 10
        }
        .task(id: "\(location.coordinate.map { cellId($0) } ?? "none")-\(month)") {
            await load()
        }
    }

    // MARK: Content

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
            Text("No \(domain.title.lowercased()) likely near you this month")
                .font(.manropeRegular(Font.bodySmall))
                .foregroundStyle(Color.textSecondary)
        }
    }

    // MARK: Helpers

    private func load() async {
        guard let coordinate = location.coordinate else {
            return
        }
        isLoading = true

        let targetDate = Calendar.current.date(from: DateComponents(month: month)) ?? Demo.now
        let loaded = await SpeciesDatabase.shared.fetchLikely(coordinate, weeksInMonth(targetDate))

        guard !Task.isCancelled else {
            return
        }
        items = loaded
        isLoading = false
    }
}
