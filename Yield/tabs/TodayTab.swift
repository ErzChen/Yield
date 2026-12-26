import SwiftUI

struct TodayTab: View {
    @Environment(SpotStore.self) private var store

    let onTrip: () -> Void
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Size.large) {
                    Text("Today")
                        .font(.besleyBold(Font.title))
                        .foregroundStyle(Color.textPrimary)
                    
                    if Demo.isOn {
                        Text("Sample data")
                            .font(.manropeRegular(Font.bodySmall))
                            .foregroundStyle(Color.textSecondary)
                    }
                    
                    if let trip = store.activeTrip {
                        Button(action: onTrip) {
                            HStack(spacing: Size.medium) {
                                Image(systemName: "figure.walk")
                                Text("Trip in progress")
                                Spacer()
                                Text(trip.startedAt, style: .timer)
                                    .monospacedDigit()
                                    .multilineTextAlignment(.trailing)
                                Image(systemName: "chevron.right")
                            }
                            .font(.manropeBold(Font.body))
                            .foregroundStyle(Color.surface)
                            .padding(Size.large)
                            .background(Color.accent, in: RoundedRectangle(cornerRadius: Radius.card))
                        }
                    }
                    
                    LastYearNudge()
                    NearbySpotsCard()
                    LikelyWeekly()
                    LikelyRankingCard()
                }
                .padding(Size.pagePadding)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.background)
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}
