import SwiftUI

struct SpeciesPickerPage: View {
    @Environment(\.dismiss) private var dismiss
    
    let onPick: (SpeciesSummary) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Size.medium) {
            header
            SpeciesSearchList {
                species in
                
                onPick(species)
                dismiss()
            }
        }
        .padding(.horizontal, Size.pagePadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.background)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            DismissButton()
        }
    }
    
    // MARK: Content

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Add species")
                .font(.besleyMedium(Font.title))
                .foregroundStyle(Color.textPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
