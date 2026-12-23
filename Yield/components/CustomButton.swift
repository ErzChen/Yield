import SwiftUI

struct CustomButton: View {
    @Environment(\.isFieldMode) private var isFieldMode
    
    let title: String
    let color: Color
    let action: () -> Void

    init(
        _ title: String,
        color: Color = Color.accent,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.color = color
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.manropeBold(Font.body))
                .foregroundStyle(Color.surface)
                .frame(maxWidth: .infinity, minHeight: isFieldMode ? Size.fieldTarget : Size.tapTarget)
                .padding(.horizontal, Size.medium)
                .background(color, in: RoundedRectangle(cornerRadius: Radius.tile))
        }
    }
}
