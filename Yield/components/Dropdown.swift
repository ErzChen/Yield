import SwiftUI

struct DropdownOption<Value: Hashable>: Identifiable {
    let value: Value
    let title: String

    var id: Value { value }
}

struct Dropdown<Value: Hashable>: View {
    let options: [DropdownOption<Value>]
    @Binding var selection: Value
    var placeholder = "Choose"

    @State private var isOpen = false

    private var dropdownHeight: CGFloat {
        min(CGFloat(options.count) * Size.tapTarget, Size.dropdownMaxHeight)
    }

    var body: some View {
        header
            .bordered(.surface, Radius.tile)
            .overlay(alignment: .bottom) {
                if isOpen {
                    list
                        .offset(y: dropdownHeight)
                }
            }
            .animation(Motion.fastSpring, value: isOpen)
    }

    private var header: some View {
        Button {
            isOpen.toggle()
        } label: {
            HStack {
                Text(options.first { $0.value == selection }?.title ?? placeholder)
                    .lineLimit(1)
                Spacer()
                Image(systemName: "chevron.down")
                    .rotationEffect(.degrees(isOpen ? 0 : -90))
                    .animation(.linear(duration: 0.05), value: isOpen)
            }
            .font(.manropeRegular(Font.body))
            .foregroundStyle(Color.textPrimary)
            .padding(Size.medium)
            .contentShape(Rectangle())
        }
    }

    private var list: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(options) { option in
                    Button {
                        selection = option.value
                        isOpen = false
                    } label: {
                        HStack {
                            Text(option.title)
                                .font(.besleyMedium(Font.body))
                                .lineLimit(1)
                            Spacer()
                            if option.value == selection {
                                Image(systemName: "checkmark")
                            }
                        }
                        .foregroundStyle(Color.textPrimary)
                        .padding(.horizontal, Size.medium)
                        .frame(maxWidth: .infinity)
                        .frame(height: Size.tapTarget)
                        .contentShape(Rectangle())
                    }
                }
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        .frame(height: dropdownHeight)
        .bordered(.surface, Radius.tile)
        .appShadow()
    }
}
