import SwiftUI

private struct HeatPick: Equatable {
    let speciesId: Int
    let month: Int
}

struct SeasonHeatmapCard: View {
    @Environment(SpotStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var spotId: Int64?
    @State private var domain: Domain?
    @State private var picked: HeatPick?
    @State private var showsAll = false
    @State private var isRevealed = false

    private let rowLimit = 6
    private var spotOptions: [DropdownOption<Int64?>] {
        [DropdownOption<Int64?>(value: nil, title: "All spots")]
            + store.spots.map {
                DropdownOption<Int64?>(value: $0.id, title: $0.name)
            }
    }

    var body: some View {
        let rows = heatRows(
            finds: store.finds.filter { spotId == nil || $0.spotId == spotId },
            checks: store.checks.filter { spotId == nil || $0.spotId == spotId }
        )
        .filter { domain == nil || $0.domain == domain?.id }
        let visibleRows = showsAll ? rows : Array(rows.prefix(rowLimit))

        VStack(alignment: .leading, spacing: Size.medium) {
            Text("Season map")
                .font(.besleyMedium(Font.heading))
                .foregroundStyle(Color.textPrimary)

            Dropdown(options: spotOptions, selection: $spotId)
                .zIndex(1)

            DomainPicker(selection: $domain, fill: Color.background)

            if rows.isEmpty {
                Text("No finds match these filters yet")
                    .font(.manropeRegular(Font.bodySmall))
                    .foregroundStyle(Color.textSecondary)
            } else {
                VStack(spacing: Size.extraSmall) {
                    monthHeader
                    ForEach(visibleRows) {
                        row in
                        
                        heatRow(row)
                            .transition(.listRow)
                    }
                }

                if rows.count > rowLimit {
                    Button {
                        withAnimation(Motion.panel) {
                            showsAll.toggle()
                        }
                    } label: {
                        Text(showsAll ? "Show less" : "Show all \(rows.count) species")
                            .font(.manropeBold(Font.bodySmall))
                            .foregroundStyle(Color.accent)
                            .frame(maxWidth: .infinity, minHeight: Size.tapTarget)
                            .contentShape(Rectangle())
                    }
                }

                Text(caption(rows))
                    .font(.manropeMedium(Font.bodySmall))
                    .foregroundStyle(Color.textPrimary)
                legend
            }
        }
        .padding(Size.large)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: Radius.card)
                .fill(Color.surface)
                .strokeBorder(Color.border, lineWidth: 1)
        }
        .onScrollVisibilityChange(threshold: 0.5) {
            isVisible in
            
            if isVisible {
                isRevealed = true
            }
        }
        .onChange(of: spotId) { replay() }
        .onChange(of: domain) { replay() }
    }

    private func replay() {
        isRevealed = false
        Task {
            try? await Task.sleep(for: .milliseconds(50))
            isRevealed = true
        }
    }

    private var monthHeader: some View {
        HStack(spacing: 2) {
            Color.clear.frame(width: Size.labelWidth, height: 1)
            ForEach(1...12, id: \.self) { month in
                Text(String(monthLetter(month).prefix(1)))
                    .font(.manropeMedium(Font.caption))
                    .foregroundStyle(Color.textSecondary)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private func heatRow(_ row: HeatRow) -> some View {
        HStack(spacing: 2) {
            Text(row.name)
                .font(.manropeRegular(Font.caption))
                .foregroundStyle(Color.textPrimary)
                .lineLimit(1)
                .frame(width: Size.labelWidth, alignment: .leading)

            ForEach(1...12, id: \.self) {
                month in
                
                let pick = HeatPick(speciesId: row.speciesId, month: month)

                Button {
                    picked = pick
                    Tutorial.shared.complete(.seasonMap)
                } label: {
                    swatch(row.cells[month - 1])
                        .scaleEffect(isRevealed || reduceMotion ? 1 : 0.3)
                        .opacity(isRevealed || reduceMotion ? 1 : 0)
                        .animation(
                            isRevealed ? Motion.spring.delay(Double(month - 1) * 0.08) : nil,
                            value: isRevealed
                        )
                        .background {
                            RoundedRectangle(cornerRadius: Size.extraSmall)
                                .strokeBorder(Color.gridLine, lineWidth: 1)
                        }
                        .overlay {
                            if picked == pick {
                                RoundedRectangle(cornerRadius: Size.extraSmall)
                                    .strokeBorder(Color.textPrimary, lineWidth: 2)
                            }
                        }
                        .aspectRatio(1, contentMode: .fit)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }

    @ViewBuilder
    private func swatch(_ cell: HeatCell) -> some View {
        let shape = RoundedRectangle(cornerRadius: Size.extraSmall)

        if cell.found > 0 && cell.looked >= Reliability.minimumDays {
            shape.fill(Color.accent.opacity(0.4 + 0.6 * cell.rate))
        } else if cell.found > 0 {
            shape.strokeBorder(Color.accent, lineWidth: 2)
        } else if cell.looked > 0 {
            shape.fill(Color.gridLine)
        } else {
            shape.strokeBorder(Color.gridLine, lineWidth: 1)
        }
    }

    private func caption(_ rows: [HeatRow]) -> String {
        guard let picked, let row = rows.first(where: { $0.speciesId == picked.speciesId }) else {
            return "Tap a square to see the count"
        }
        let cell = row.cells[picked.month - 1]
        let month = monthLetter(picked.month)

        if cell.looked == 0 {
            return "\(row.name), \(month): no visits yet"
        }
        return "\(row.name), \(month): found on \(cell.found) of \(cell.looked) \(cell.looked == 1 ? "day" : "days")"
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: Size.extraSmall) {
            HStack(spacing: Size.large) {
                key(HeatCell(found: 3, looked: 3), "Found, darker is more often")
                key(HeatCell(found: 1, looked: 1), "Found, few visits")
            }
            HStack(spacing: Size.large) {
                key(HeatCell(found: 0, looked: 1), "Looked, nothing")
                key(HeatCell(found: 0, looked: 0), "No visits")
            }
        }
    }

    private func key(_ cell: HeatCell, _ title: String) -> some View {
        HStack(spacing: Size.extraSmall) {
            swatch(cell)
                .frame(width: Size.medium, height: Size.medium)
            Text(title)
                .font(.manropeRegular(Font.caption))
                .foregroundStyle(Color.textSecondary)
        }
    }
}
