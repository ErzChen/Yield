import SwiftUI

struct FindSummary: View {
    let find: DraftFind
    
    var body: some View {
        HStack(spacing: Size.medium) {
            SpeciesPhoto(speciesId: find.species.id, urlString: find.species.url)
                .frame(width: Size.speciesThumb, height: Size.speciesThumb)
                .clipShape(RoundedRectangle(cornerRadius: Radius.tile))
            VStack(alignment: .leading, spacing: 0) {
                Text(find.species.common_name)
                    .font(.besleyMedium(Font.body))
                    .foregroundStyle(Color.textPrimary)
                    .lineLimit(1)
                Text("Amount: \(find.amount)")
                    .font(.manropeRegular(Font.label))
                    .foregroundStyle(Color.textSecondary)
            }
            Spacer()
        }
    }
}

struct FindAlert: View {
    let find: DraftFind
    let spotName: String
    let onAdd: () -> Void
    let onCancel: () -> Void

    var body: some View {
        ZStack {
            Color.overlay
                .ignoresSafeArea()
                .onTapGesture(perform: onCancel)

            VStack(alignment: .leading, spacing: Size.large) {
                Text("Add to \(spotName)?")
                    .font(.besleyMedium(Font.subtitle))
                    .foregroundStyle(Color.textPrimary)
                FindSummary(find: find)
                HStack(spacing: Size.small) {
                    Button(action: onCancel) {
                        Text("Cancel")
                            .font(.manropeBold(Font.body))
                            .foregroundStyle(Color.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(Size.medium)
                            .bordered(.background, Radius.tile)
                    }
                    CustomButton("Add find", action: onAdd)
                }
            }
            .padding(Size.extraLarge)
            .bordered(.surface, Radius.card)
            .appShadow()
            .padding(Size.extraExtraLarge)
        }
        
    }
}
