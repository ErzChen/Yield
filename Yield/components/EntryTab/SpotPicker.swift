import SwiftUI

struct SpotPicker: View {
    let spots: [Spot]
    @Binding var selection: Spot?

    var body: some View {
        Dropdown(
            options: spots.map { DropdownOption(value: $0.id, title: $0.name) },
            selection: Binding<Int64?>(
                get: { selection?.id },
                set: { id in selection = spots.first { $0.id == id } }
            ),
            placeholder: "Choose a spot"
        )
    }
}
