import SwiftUI

struct IdentifyResultsPage: View {
    @Environment(\.dismiss) private var dismiss
    
    let result: IdentifyResult
    let photos: [UIImage]

    @State private var selectedIndex = 0
    @State private var refImages: [SpeciesImage] = []
    @State private var openedSpecies: SpeciesSummary?
    @State private var isLoadingRef = true

    private var selectedMatch: SpeciesMatch? {
        result.matches.indices.contains(selectedIndex) ? result.matches[selectedIndex] : nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Size.large) {
                if let match = selectedMatch {
                    Text("Possible matches")
                        .font(.besleyBold(Font.title))
                        .foregroundStyle(Color.textPrimary)

                    VStack(spacing: Size.small) {
                        userGallery
                        referenceGallery(match)
                    }

                    warning
                    chooser
                    openButton(match)
                } else {
                    Text("No matches")
                        .font(.besleyBold(Font.title))
                        .foregroundStyle(Color.textPrimary)

                    noMatchCard
                    backButton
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
                    .overlay(ProgressView())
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
    
    private var noMatchCard: some View {
        VStack(spacing: Size.large) {
            VStack(spacing: Size.small) {
                Text("No confident match")
                    .font(.besleyMedium(Font.subtitle))
                    .foregroundStyle(Color.textPrimary)
                Text("The model couldn't settle on one species from these photos")
                    .font(.manropeRegular(Font.body))
                    .foregroundStyle(Color.textSecondary)
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: Size.medium) {
                HStack(alignment: .top, spacing: Size.large) {
                    example(isGood: false, label: "Off to the side")
                    example(isGood: true, label: "Centred and close")
                }

                Text("The model only looks inside the dashed square. Shaded areas are ignored")
                    .font(.manropeRegular(Font.bodySmall))
                    .foregroundStyle(Color.textSecondary)
                    .multilineTextAlignment(.center)
            }

            Rectangle()
                .fill(Color.border)
                .frame(height: 1)

            VStack(alignment: .leading, spacing: Size.medium) {
                tip("sun.max", "Use even light and avoid harsh shadows")
                tip("photo.stack", "Add photos from other angles, like top, side and underneath")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(Size.extraExtraLarge)
        .frame(maxWidth: .infinity)
        .bordered(.surface, Radius.card)
    }
    
    private func example(isGood: Bool, label: String) -> some View {
        VStack(spacing: Size.small) {
            Group {
                GeometryReader {
                    proxy in
                    
                    let width = proxy.size.width
                    let height = proxy.size.height
                    let band = (height - width) / 2
                    let iconSize = isGood ? width * 0.62 : width * 0.3
                    
                    ZStack {
                        VStack(spacing: 0) {
                            Color.textPrimary.opacity(0.12)
                                .frame(height: band)
                            Spacer()
                            Color.textPrimary.opacity(0.12)
                                .frame(height: band)
                        }
                        
                        Rectangle()
                            .strokeBorder(
                                Color.accent,
                                style: StrokeStyle(lineWidth: 2, dash: [6, 4])
                            )
                            .frame(width: width, height: width)
                        
                        Image("mushroom-icon")
                            .renderingMode(.template)
                            .resizable()
                            .scaledToFit()
                            .foregroundStyle(Color.accent)
                            .frame(width: iconSize, height: iconSize)
                            .position(
                                x: isGood ? width / 2 : width * 0.28,
                                y: isGood ? height / 2 : band
                            )
                    }
                    .frame(width: width, height: height)
                }
            }
            .background(Color.background)
            .aspectRatio(3 / 4, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: Radius.tile))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.tile)
                    .strokeBorder(Color.border, lineWidth: 1)
            }

            HStack(spacing: Size.extraSmall) {
                Image(systemName: isGood ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundStyle(isGood ? Color.accent : Color.failure)
                Text(label)
                    .foregroundStyle(Color.textPrimary)
            }
            .font(.manropeMedium(Font.bodySmall))
        }
        .frame(maxWidth: .infinity)
    }

    private func tip(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Size.medium) {
            Image(systemName: symbol)
                .font(.system(size: Size.iconInline))
                .foregroundStyle(Color.textSecondary)
                .frame(width: Size.iconBox)
            Text(text)
                .font(.manropeRegular(Font.body))
                .foregroundStyle(Color.textPrimary)
        }
    }

    private var backButton: some View {
        Button {
            dismiss()
        } label: {
            Text("Back to photos")
                .font(.manropeBold(Font.body))
                .foregroundStyle(Color.surface)
                .frame(maxWidth: .infinity)
                .padding(Size.medium)
                .background {
                    RoundedRectangle(cornerRadius: Radius.tile)
                        .fill(Color.accent)
                }
        }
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
