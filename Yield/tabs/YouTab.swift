import SwiftUI

struct YouTab: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Size.large) {
                Text("You")
                    .font(.besleyBold(Font.title))
                    .foregroundStyle(Color.textPrimary)
            }
            .padding(Size.pagePadding)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
