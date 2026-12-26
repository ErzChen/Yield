import SwiftUI

private struct Credit: Identifiable {
    let title: String
    let text: String

    var id: String { title }
}

private let credits: [Credit] = [
    Credit(
        title: "Species photos",
        text: "iNaturalist contributors, under CC0, CC BY, CC BY-SA, CC BY-NC and CC BY-NC-SA licences. Photographers are credited on each species page."
    ),
    Credit(
        title: "Species data",
        text: "Names and seasonal sighting patterns from iNaturalist."
    ),
    Credit(
        title: "Satellite imagery",
        text: "Global satellite imagery from the ESA WorldCover Sentinel-2 2021 RGB composite (CC BY 4.0), processed into custom offline map tiles."
    ),
    Credit(
        title: "Sound identification",
        text: "Perch 2.0 by Google (Apache 2.0), converted to Core ML, with a classifier trained for Yield."
    ),
    Credit(
        title: "Training data",
        text: "Photos and recordings from iNaturalist, GBIF, Mushroom Observer, Xeno-canto and Wikimedia Commons, under CC0, CC BY, CC BY-SA, CC BY-NC and CC BY-NC-SA licences. Background sounds from the ESC-50 dataset by Karol J. Piczak (CC BY-NC)."
    ),
    Credit(
        title: "Database library",
        text: "GRDB.swift (MIT licence)."
    ),
    Credit(
        title: "Fonts",
        text: "Besley and Manrope (SIL Open Font License)."
    ),
    Credit(
        title: "Category images",
        text: "Photography from Unsplash, used under the Unsplash License."
    )
]

struct TrainingCreditsPage: View {
    @State private var lines: [String] = []

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Size.small) {
                Text("Licences: creativecommons.org/licenses")
                ForEach(lines.indices, id: \.self) { index in
                    Text(lines[index])
                }
            }
            .font(.manropeRegular(Font.label))
            .foregroundStyle(Color.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Size.pagePadding)
        }
        .background(Color.background)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            DismissButton()
        }
        .task {
            guard let url = Bundle.main.url(forResource: "training_credits", withExtension: "txt"),
                  let text = try? String(contentsOf: url, encoding: .utf8) else { return }
            lines = text.components(separatedBy: "\n")
        }
    }
}

struct AboutPage: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Size.large) {
                Text("About")
                    .font(.besleyBold(Font.title))
                    .foregroundStyle(Color.textPrimary)

                ForEach(credits) { credit in
                    VStack(alignment: .leading, spacing: Size.extraSmall) {
                        Text(credit.title)
                            .font(.besleyMedium(Font.heading))
                            .foregroundStyle(Color.textPrimary)
                        Text(credit.text)
                            .font(.manropeRegular(Font.bodySmall))
                            .foregroundStyle(Color.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cardStyle()
                }
                
                NavigationLink("All training data creators") {
                    TrainingCreditsPage()
                }
                .font(.manropeBold(Font.body))
                .foregroundStyle(Color.accent)
            }
            .padding(.horizontal, Size.pagePadding)
            .padding(.bottom, Size.pagePadding)
        }
        .scrollIndicators(.hidden)
        .background(Color.background)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            DismissButton()
        }
    }
}
