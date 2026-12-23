import SwiftUI

struct SpeciesRowCard: View {
    let species: SpeciesSummary
    var fill = Color.surface
    var radius = Radius.card
    
    var body: some View {
        HStack(spacing: Size.medium) {
            SpeciesPhoto(speciesId: species.id, urlString: species.url)
                .frame(width: Size.speciesThumb, height: Size.speciesThumb)
                .clipShape(RoundedRectangle(cornerRadius: Radius.tile))
            VStack(alignment: .leading, spacing: 0) {
                Text(species.common_name)
                    .font(.besleyMedium(Font.body))
                    .foregroundStyle(Color.textPrimary)
                    .lineLimit(1)
                Text(species.sci_name)
                    .font(.manropeRegular(Font.label))
                    .italic()
                    .foregroundStyle(Color.textSecondary)
                    .lineLimit(1)
            }
            Spacer()
        }
        .padding(Size.small)
        .frame(maxWidth: .infinity, alignment: .leading)
        .bordered(fill, radius)
    }
}

struct AddFindPage: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selected: SpeciesSummary?

    let spotName: String
    let onSave: (SpeciesSummary, Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Size.medium) {
            header
            SpeciesSearchList(
                bottomPadding: selected == nil ? 0 : Size.spotModalMaxHeight
            ) { species in
                withAnimation(Motion.panel) {
                    selected = species
                }
            }
        }
        .padding(.horizontal, Size.pagePadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.background)
        .overlay(alignment: .bottom) {
            if let species = selected {
                FindInputModal(
                    species: species,
                    onSave: {
                        amount in

                        onSave(species, amount)
                        dismiss()
                    },
                    onCancel: closeModal
                )
                .id(species.id)
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar {
            DismissButton()
        }
    }
    
    // MARK: Content

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Add find")
                .font(.besleyMedium(Font.title))
                .foregroundStyle(Color.textPrimary)
            Text(spotName)
                .font(.manropeRegular(Font.body))
                .foregroundStyle(Color.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    // MARK: Helpers
    
    private func closeModal() {
        withAnimation(Motion.panel) {
            selected = nil
        }
    }
}

struct FindInputModal: View {
    @State private var amount: Int = 1

    let species: SpeciesSummary
    let onSave: (Int) -> Void
    let onCancel: () -> Void

    var body: some View {
        SheetModal(onClose: onCancel) {
            SpeciesRowCard(
                species: species,
                fill: Color.background,
                radius: Radius.tile
            )

            HStack {
                Text("Amount")
                    .font(.manropeRegular(Font.body))
                    .foregroundStyle(Color.textSecondary)
                Spacer()
                HStack(spacing: Size.small) {
                    AmountStepper(amount: $amount)
                }
            }
            .padding(.top, Size.medium)
        } footer: {
            CustomButton("Save find") {
                onSave(amount)
            }
        }
    }
}
