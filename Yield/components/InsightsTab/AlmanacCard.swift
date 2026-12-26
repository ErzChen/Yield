import SwiftUI

struct AlmanacCard: View {
    @Environment(SpotStore.self) private var store
    
    private var preview: String {
        guard let next = outlook(finds: store.finds, checks: store.checks).first else {
            return "Your year in review, month by month"
        }
        return next.daysUntil == 0
            ? "\(next.name) may be out now"
            : "\(next.name) from about \(dayLabel(next.start))"
    }

    var body: some View {
        NavigationLink {
            AlmanacPage()
        } label: {
            HStack(spacing: Size.medium) {
                Image(systemName: "book.closed")
                    .font(.system(size: Size.iconFeature))
                    .foregroundStyle(Color.accent)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Your almanac")
                        .font(.besleyMedium(Font.heading))
                        .foregroundStyle(Color.textPrimary)
                    Text(preview)
                        .font(.manropeRegular(Font.bodySmall))
                        .foregroundStyle(Color.textSecondary)
                        .multilineTextAlignment(.leading)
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

struct AlmanacPage: View {
    @Environment(SpotStore.self) private var store
    
    @State private var selectedYear = Calendar.current.component(.year, from: Demo.now)
    @State private var visibleUpcoming = 3
    @State private var visibleSpecies = 3
    @State private var visibleMissed = 3

    var body: some View {
        let years = loggedYears(finds: store.finds, checks: store.checks)
        let year = years.contains(selectedYear) ? selectedYear : (years.first ?? selectedYear)
        let review = yearReview(year: year, finds: store.finds, checks: store.checks)
        let upcoming = outlook(finds: store.finds, checks: store.checks)

        ScrollView {
            VStack(alignment: .leading, spacing: Size.extraExtraLarge) {
                Text("Almanac")
                    .font(.besleyBold(Font.title))
                    .foregroundStyle(Color.textPrimary)

                comingUp(upcoming)

                if !years.isEmpty {
                    VStack(alignment: .leading, spacing: Size.medium) {
                        heading("Year in review")
                        Dropdown(
                            options: years.map { DropdownOption(value: $0, title: String($0)) },
                            selection: Binding(get: { year }, set: { selectedYear = $0 })
                        )
                        .zIndex(1)
                        Text(summary(review, year))
                            .font(.besleyRegular(Font.subtitle))
                            .foregroundStyle(Color.textPrimary)
                    }
                    .zIndex(1)

                    VStack(alignment: .leading, spacing: Size.extraExtraLarge) {
                        monthByMonth(review)
                        speciesList("Species", review.species, $visibleSpecies)
                        speciesList(missedTitle(year), review.missed, $visibleMissed)
                    }
                    .transition(.listRow)
                    .id(year)
                }
            }
            .padding(.horizontal, Size.pagePadding)
            .padding(.bottom, Size.pagePadding)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .completes(.almanac)
        .scrollIndicators(.hidden)
        .background(Color.background)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            DismissButton()
        }
    }

    // MARK: Content

    private func heading(_ title: String) -> some View {
        Text(title)
            .font(.besleyMedium(Font.heading))
            .foregroundStyle(Color.textPrimary)
    }

    private func detail(_ text: String) -> some View {
        Text(text)
            .font(.manropeRegular(Font.bodySmall))
            .foregroundStyle(Color.textSecondary)
            .multilineTextAlignment(.leading)
    }

    private func comingUp(_ items: [Outlook]) -> some View {
        VStack(alignment: .leading, spacing: Size.small) {
            heading("Coming up")

            if items.isEmpty {
                detail("Nothing from your past visits falls in the next two months")
            }

            ForEach(items.prefix(visibleUpcoming)) {
                item in
                
                if let spot = store.spots.first(where: { $0.id == item.spotId }) {
                    NavigationLink {
                        SpotPage(spot: spot)
                    } label: {
                        outlookRow(item, spot.name)
                    }
                    .transition(.listRow)
                }
            }
            
            ShowMoreButtons(
                visible: $visibleUpcoming,
                total: items.count,
                step: 3
            )
        }
    }

    private func outlookRow(
        _ item: Outlook,
        _ spotName: String
    ) -> some View {
        let timing = item.daysUntil == 0
            ? "Check now"
            : "In \(item.daysUntil) \(item.daysUntil == 1 ? "day" : "days")"
        let window = item.start == item.end
            ? dayLabel(item.start)
            : "\(dayLabel(item.start)) to \(dayLabel(item.end))"

        return VStack(alignment: .leading, spacing: Size.extraSmall) {
            HStack(alignment: .firstTextBaseline) {
                Text(item.name)
                    .font(.besleyMedium(Font.body))
                    .foregroundStyle(Color.textPrimary)
                Spacer()
                Text(timing)
                    .font(.manropeBold(Font.bodySmall))
                    .foregroundStyle(Color.accent)
            }
            detail("\(spotName), usually \(window)")
            detail("Found in \(item.foundYears) of \(item.lookedYears) \(item.lookedYears == 1 ? "year" : "years") you looked")
            if let amount = item.typicalAmount {
                detail("Typical amount: \(amount)")
            }
        }
        .padding(Size.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .bordered(.surface, Radius.card)
    }

    @ViewBuilder
    private func monthByMonth(_ review: YearReview) -> some View {
        if !review.months.isEmpty {
            VStack(alignment: .leading, spacing: Size.small) {
                heading("Month by month")
                ForEach(review.months) { log in
                    HStack(alignment: .firstTextBaseline, spacing: Size.medium) {
                        Text(monthLetter(log.month))
                            .font(.manropeBold(Font.bodySmall))
                            .foregroundStyle(Color.accent)
                            .frame(width: Size.tapTarget, alignment: .leading)
                        Text(log.names.joined(separator: ", "))
                            .font(.manropeRegular(Font.body))
                            .foregroundStyle(Color.textPrimary)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func speciesList(
        _ title: String,
        _ items: [SpeciesYear],
        _ visible: Binding<Int>
    ) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: Size.small) {
                heading(title)
                ForEach(items.prefix(visible.wrappedValue)) {
                    item in
                    
                    speciesRow(item)
                        .transition(.listRow)
                }
                ShowMoreButtons(
                    visible: visible,
                    total: items.count,
                    step: 3
                )
            }
        }
    }

    private func speciesRow(_ item: SpeciesYear) -> some View {
        let style = Date.FormatStyle.dateTime.month(.abbreviated).day()
        let dates = item.first == item.last
            ? item.first.formatted(style)
            : "\(item.first.formatted(style)) to \(item.last.formatted(style))"

        return VStack(alignment: .leading, spacing: Size.extraSmall) {
            Text(item.name)
                .font(.besleyMedium(Font.body))
                .foregroundStyle(Color.textPrimary)
            detail("\(dates), \(item.days) \(item.days == 1 ? "day" : "days"), \(item.total) total")
            if let note = item.note {
                detail(note)
            }
        }
        .padding(Size.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .bordered(.surface, Radius.card)
    }

    // MARK: Helpers

    private func missedTitle(_ year: Int) -> String {
        year == Calendar.current.component(.year, from: Demo.now)
            ? "Found in \(year - 1), not yet this year"
            : "Found in \(year - 1), not in \(year)"
    }

    private func summary(_ review: YearReview, _ year: Int) -> String {
        let days = review.daysOut == 1 ? "day" : "days"
        let spots = review.spotCount == 1 ? "spot" : "spots"
        return "\(review.daysOut) \(days) out across \(review.spotCount) \(spots) in \(year). "
            + "You found something on \(review.findDays) of them, \(review.species.count) species in all."
    }
}
