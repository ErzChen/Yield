import SwiftUI

struct SpotPicker: View {
    let spots: [Spot]

    @Binding var selection: Spot?
    @State private var isOpen = false

    private var dropdownHeight: CGFloat {
        min(CGFloat(spots.count) * Size.tapTarget, Size.dropdownMaxHeight)
    }

    var body: some View {
        header
            .bordered(.surface, Radius.tile)
            .overlay(alignment: .bottom) {
                if isOpen {
                    dropdown
                        .offset(y: dropdownHeight)
                }
            }
            .animation(Motion.fastSpring, value: isOpen)
    }
    
    // MARK: Content

    private var header: some View {
        Button {
            isOpen = !isOpen
        } label: {
            HStack {
                Text(selection?.name ?? "Choose a spot")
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

    private var dropdown: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(spots) {
                    spot in

                    Button {
                        selection = spot
                        isOpen = false
                    } label: {
                        HStack {
                            Text(spot.name)
                                .font(.besleyMedium(Font.body))
                            Spacer()
                            if selection?.id == spot.id {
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
