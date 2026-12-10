import SwiftUI

struct SpotPicker: View {
    let spots: [Spot]
    
    @Binding var selection: Spot?
    @State private var isOpen = false
    
    var body: some View {
        VStack(spacing: 0) {
            header
            
            if isOpen {
                Rectangle()
                    .fill(Color.border)
                    .frame(height: 1)
                ViewThatFits(in: .vertical) {
                    list
                    ScrollView {
                        list
                    }
                    .frame(maxHeight: Size.dropdownMaxHeight)
                }
            }
        }
        .bordered(.surface, Radius.tile)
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
    
    private var list: some View {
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
                    .padding(Size.medium)
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
            }
        }
    }
}
