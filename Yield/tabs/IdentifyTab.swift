import SwiftUI

private enum IdentifyMode: String {
    case photo = "Photo"
    case sound = "Sound"
}

struct IdentifyTab: View {
    @State private var mode = IdentifyMode.photo
    @State private var photos: [UIImage] = []
    @State private var isReviewing = false

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: Size.large) {
                Text("Identify")
                    .font(.besleyBold(Font.title))
                    .foregroundStyle(Color.textPrimary)

                HStack(spacing: Size.small) {
                    modeButton(.photo)
                    modeButton(.sound)
                }

                switch mode {
                case .photo:
                    PhotoView(photos: $photos, isReviewing: $isReviewing)
                        .fadeIn()
                case .sound:
                    SoundView()
                        .fadeIn()
                }
            }
            .padding(Size.pagePadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color.background)
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private func modeButton(_ option: IdentifyMode) -> some View {
        let isSelected = mode == option

        return Button {
            mode = option
        } label: {
            Text(option.rawValue)
                .font(.manropeMedium(Font.bodySmall))
                .foregroundStyle(isSelected ? Color.surface : Color.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: Size.tapTarget)
                .bordered(isSelected ? .accent : .surface, Radius.tile)
        }
    }
}
