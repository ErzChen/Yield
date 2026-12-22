import SwiftUI
import Charts

struct FindsByMonthCard: View {
    @Environment(SpotStore.self) private var store
    
    var body: some View {
        let counts = findDaysByMonth(finds: store.finds)
        let domainById: [String: Domain] = Dictionary(
            uniqueKeysWithValues: domains.map { ($0.id, $0) }
        )
        
        VStack(alignment: .leading, spacing: Size.small) {
            Text("When you find things")
                .font(.besleyMedium(Font.heading))
                .foregroundStyle(Color.textPrimary)
            
            if counts.isEmpty {
                Text("Log a few finds to see this chart")
                    .font(.manropeRegular(Font.bodySmall))
                    .foregroundStyle(Color.textSecondary)
            } else {
                Chart(counts) {
                    item in

                    BarMark(
                        x: .value("Month", monthLetter(item.month)),
                        y: .value("Days", item.days)
                    )
                    .foregroundStyle(by: .value("Domain", domainById[item.domain]?.title ?? "Unknown"))
                }
                .chartForegroundStyleScale(
                    domain: domains.map(\.title),
                    range: domains.map(\.color)
                )
                .chartLegend(position: .bottom, alignment: .leading) {
                    HStack(spacing: Size.large) {
                        ForEach(domains) {
                            domain in
                            
                            HStack(spacing: Size.extraSmall) {
                                Circle()
                                    .fill(domain.color)
                                    .frame(width: Size.small, height: Size.small)
                                
                                Text(domain.title)
                                    .font(.manropeRegular(Font.caption))
                                    .foregroundStyle(Color.textSecondary)
                            }
                        }
                    }
                }
                .chartXScale(domain: (1...12).map(monthLetter))
                .chartXAxis {
                    AxisMarks(values: (1...12).map(monthLetter)) {
                        value in

                        AxisValueLabel()
                            .font(.manropeRegular(Font.caption))
                            .foregroundStyle(Color.textSecondary)
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading) {
                        _ in

                        AxisGridLine().foregroundStyle(Color.gridLine)
                        AxisValueLabel()
                            .font(.manropeRegular(Font.caption))
                            .foregroundStyle(Color.textSecondary)
                    }
                }
                .chartYAxisLabel(position: .leading, alignment: .center) {
                    Text("Days")
                        .font(.manropeRegular(Font.caption))
                        .foregroundStyle(Color.textSecondary)
                }
                .frame(height: Size.chart)

                Text("Days with a find, across all years")
                    .font(.manropeRegular(Font.bodySmall))
                    .foregroundStyle(Color.textSecondary)
            }
        }
        .cardStyle()
    }
}
