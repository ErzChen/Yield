import SwiftUI

struct SearchBar: View {
    let prompt: String
    @Binding var text: String

    var body: some View {
        HStack(spacing: Size.small) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: Size.iconInline))
                .foregroundStyle(Color.textSecondary)

            TextField(
                "",
                text: $text,
                prompt: Text(prompt).foregroundStyle(Color.textSecondary)
            )
            .font(.manropeRegular(Font.body))
            .foregroundStyle(Color.textPrimary)
            .submitLabel(.search)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: Size.iconInline))
                        .foregroundStyle(Color.textSecondary)
                }
            }
        }
        .padding(Size.medium)
        .bordered(.surface, Radius.tile)
    }
}
