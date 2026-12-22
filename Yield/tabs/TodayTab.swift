import SwiftUI

struct TodayTab: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Size.large) {
                    Text("Today")
                        .font(.besleyBold(Font.title))
                        .foregroundStyle(Color.textPrimary)
                    NearbySpotsCard()
                    LikelyWeekly()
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
