import SwiftUI

struct CustomButton: View {
    @Environment(\.isFieldMode) private var isFieldMode

    let title: String
    let color: Color
    let isOutlined: Bool
    let action: () -> Void

    init(
        _ title: String,
        color: Color = Color.accent,
        isOutlined: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.color = color
        self.isOutlined = isOutlined
        self.action = action
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.tile)

        Button(action: action) {
            Text(title)
                .font(.manropeBold(Font.body))
                .foregroundStyle(isOutlined ? Color.textPrimary : Color.surface)
                .frame(maxWidth: .infinity, minHeight: isFieldMode ? Size.fieldTarget : Size.tapTarget)
                .padding(.horizontal, Size.medium)
                .background(isOutlined ? Color.background : color, in: shape)
                .overlay {
                    if isOutlined {
                        shape.strokeBorder(Color.border, lineWidth: 1)
                    }
                }
        }
    }
}

struct ShowMoreButtons: View {
    @Binding var visible: Int
    let total: Int
    let step: Int

    var body: some View {
        if total > step {
            HStack {
                if visible > step {
                    button("Show less") {
                        withAnimation(Motion.panel) { visible = step }
                    }
                }
                if visible < total {
                    button("Show more") {
                        withAnimation(Motion.panel) { visible += step }
                    }
                }
            }
            .fadeIn()
            .transition(.identity)
            .id(visible)
        }
    }

    private func button(
        _ title: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.manropeBold(Font.bodySmall))
                .foregroundStyle(Color.accent)
                .frame(maxWidth: .infinity, minHeight: Size.tapTarget)
                .contentShape(Rectangle())
        }
    }
}
