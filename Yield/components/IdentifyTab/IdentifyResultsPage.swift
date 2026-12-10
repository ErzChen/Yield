import SwiftUI

struct IdentifyResultsPage: View {
    let result: IdentifyResult
    let photos: [UIImage]

    @State private var selectedIndex = 0
    @State private var refImages: [SpeciesImage] = []
    @State private var isLoadingRef = true
    @State private var openedSpecies: SpeciesSummary?

    private var selectedMatch: SpeciesMatch? {
        result.matches.indices.contains(selectedIndex) ? result.matches[selectedIndex] : nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Size.large) {
                Text("Possible matches")
                    .font(.besleyBold(Font.title))
                    .foregroundStyle(Color.textPrimary)

                VStack(spacing: Size.small) {
                    userGallery
                    if let match = selectedMatch {
                        referenceGallery(match)
                    }
                }

                warning

                if let match = selectedMatch {
                    chooser
                    openButton(match)
                } else {
                    noMatch
                }
            }
            .padding(.horizontal, Size.pagePadding)
            .padding(.bottom, Size.pagePadding)
        }
        .scrollIndicators(.hidden)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.background)
        .navigationBarBackButtonHidden(true)
        .navigationDestination(item: $openedSpecies) {
            species in

            SpeciesDetailView(species: species)
        }
        .toolbar {
            DismissButton()
        }
        .task(id: selectedMatch?.species.id) {
            await loadReference()
        }
    }

    // MARK: Content

    private var userGallery: some View {
        TabView {
            ForEach(photos.indices, id: \.self) {
                index in

                Color.clear
                    .overlay {
                        Image(uiImage: photos[index])
                            .resizable()
                            .scaledToFill()
                    }
                    .clipped()
            }
        }
        .tabViewStyle(.page)
        .frame(height: Size.compareImage)
        .clipShape(RoundedRectangle(cornerRadius: Radius.card))
        .overlay(alignment: .topLeading) {
            galleryLabel("Your photos")
        }
    }

    private func referenceGallery(_ match: SpeciesMatch) -> some View {
        return Group {
            if isLoadingRef {
                Color.surface
                    .overlay {
                        ProgressView()
                    }
            } else if refImages.isEmpty {
                Color.surface
                    .overlay {
                        VStack(spacing: Size.small) {
                            Image(systemName: "photo")
                            Text("No reference photos")
                                .font(.manropeRegular(Font.bodySmall))
                        }
                        .foregroundStyle(Color.textSecondary)
                    }
            } else {
                TabView {
                    ForEach(refImages) {
                        image in

                        SpeciesPhoto(
                            speciesId: match.species.id,
                            position: image.position,
                            urlString: image.url
                        )
                        .overlay(alignment: .bottomLeading) {
                            if let credit = image.attribution {
                                Text(credit)
                                    .font(.manropeRegular(Font.caption))
                                    .foregroundStyle(Color.surface)
                                    .padding(Size.small)
                                    .background(Color.overlay)
                            }
                        }
                    }
                }
                .tabViewStyle(.page)
                .id(match.species.id)
            }
        }
        .frame(height: Size.compareImage)
        .clipShape(RoundedRectangle(cornerRadius: Radius.card))
        .overlay(alignment: .topLeading) {
            galleryLabel("\(match.species.common_name)")
        }
    }

    private func galleryLabel(_ text: String) -> some View {
        Text(text)
            .font(.manropeBold(Font.caption))
            .foregroundStyle(Color.surface)
            .lineLimit(1)
            .padding(.horizontal, Size.medium)
            .padding(.vertical, Size.extraSmall)
            .background(Capsule().fill(Color.overlay))
            .padding(Size.small)
    }

    private var warning: some View {
        HStack(alignment: .firstTextBaseline, spacing: Size.small) {
            Image(systemName: "exclamationmark.triangle.fill")
            Text("A photo match can be wrong. Never eat anything based on it.")
        }
        .font(.manropeBold(Font.body))
        .foregroundStyle(Color.failure)
        .padding(Size.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.failure.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: Radius.tile))
    }

    private var chooser: some View {
        VStack(alignment: .leading, spacing: Size.small) {
            Text("Compare with")
                .font(.besleyMedium(Font.heading))
                .foregroundStyle(Color.textPrimary)

            ForEach(result.matches.indices, id: \.self) {
                index in

                Button {
                    selectedIndex = index
                } label: {
                    matchRow(result.matches[index], isSelected: index == selectedIndex)
                }
            }

            Text("Model score is how sure the model is, not a guarantee")
                .font(.manropeRegular(Font.bodySmall))
                .foregroundStyle(Color.textSecondary)
        }
    }

    private func matchRow(_ match: SpeciesMatch, isSelected: Bool) -> some View {
        SpeciesRowCard(species: match.species)
            .overlay {
                RoundedRectangle(cornerRadius: Radius.card)
                    .strokeBorder(Color.accent, lineWidth: isSelected ? 2 : 0)
            }
            .overlay(alignment: .trailing) {
                HStack(spacing: Size.small) {
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(Color.accent)
                    }
                    Text("\(Int((match.confidence * 100).rounded()))%")
                        .font(.manropeMedium(Font.bodySmall))
                        .monospacedDigit()
                        .foregroundStyle(Color.textSecondary)
                }
                .padding(.trailing, Size.large)
            }
    }

    private func openButton(_ match: SpeciesMatch) -> some View {
        Button {
            openedSpecies = match.species
        } label: {
            Text("Open \(match.species.common_name)")
                .font(.manropeBold(Font.body))
                .foregroundStyle(Color.surface)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
                .padding(Size.medium)
                .background {
                    RoundedRectangle(cornerRadius: Radius.tile)
                        .fill(Color.accent)
                }
        }
    }

    private var noMatch: some View {
        VStack(alignment: .leading, spacing: Size.small) {
            Text("No confident match")
                .font(.besleyMedium(Font.heading))
                .foregroundStyle(Color.textPrimary)
            Text("Try a closer photo with the subject in the middle, in better light, or add more photos from different angles")
                .font(.manropeRegular(Font.body))
                .foregroundStyle(Color.textSecondary)
        }
        .padding(Size.large)
        .frame(maxWidth: .infinity, alignment: .leading)
        .bordered(.surface, Radius.card)
    }

    // MARK: Helpers

    private func loadReference() async {
        guard let match = selectedMatch else {
            refImages = []
            return
        }

        isLoadingRef = true
        let images = await SpeciesDatabase.shared.images(match.species.id)
        guard !Task.isCancelled else {
            return
        }
        refImages = images
        isLoadingRef = false
    }
}
