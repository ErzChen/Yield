import SwiftUI

struct AmountStepper: View {
    @Environment(\.isFieldMode) private var isFieldMode
    
    @Binding var amount: Int
    @FocusState private var focused: Bool
    
    private var target: CGFloat {
        isFieldMode ? Size.fieldTarget : Size.tapTarget
    }

    var body: some View {
        Button {
            amount -= 1
        } label: {
            Image(systemName: "minus")
                .font(.system(size: Size.iconInline, weight: .semibold))
                .frame(width: target, height: target)
                .background(Color.background)
                .clipShape(Circle())
                .contentShape(Circle())
                .foregroundStyle(Color.textPrimary)
        }
        .disabled(amount <= 1)
        .opacity(amount <= 1 ? 0.4 : 1)
        
        TextField("1", value: $amount, format: .number)
            .onChange(of: amount) {
                amount = min(max(amount, 1), 999)
            }
            .focused($focused)
            .keyboardType(.numberPad)
            .monospacedDigit()
            .multilineTextAlignment(.center)
            .frame(width: Size.stepperFieldWidth, height: target)
            .bordered(.background, Radius.tile)
            .foregroundStyle(Color.textPrimary)
        
        Button {
            amount += 1
        } label: {
            Image(systemName: "plus")
                .font(.system(size: Size.iconInline, weight: .semibold))
                .frame(width: target, height: target)
                .background(Color.background)
                .clipShape(Circle())
                .contentShape(Circle())
                .foregroundStyle(Color.textPrimary)
        }
        .disabled(amount >= 999)
        .opacity(amount >= 999 ? 0.4 : 1)
    }
}
