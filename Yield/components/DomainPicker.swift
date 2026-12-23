import SwiftUI

struct DomainPicker: View {
    @Environment(\.isFieldMode) private var isFieldMode
    
    private let fill: Color
    private let showsAll: Bool
    private let isSelected: (Domain?) -> Bool
    private let onTap: (Domain?) -> Void

    init(selection: Binding<String>, fill: Color = Color.surface) {
        self.fill = fill
        showsAll = false
        isSelected = { selection.wrappedValue == $0?.id }
        onTap = { if let id = $0?.id { selection.wrappedValue = id } }
    }

    init(selection: Binding<Domain?>, fill: Color = Color.surface) {
        self.fill = fill
        showsAll = true
        isSelected = { selection.wrappedValue == $0 }
        onTap = { selection.wrappedValue = $0 }
    }

    init(selection: Binding<Set<String>>, fill: Color = Color.surface) {
        self.fill = fill
        showsAll = false
        isSelected = { selection.wrappedValue.contains($0?.id ?? "") }
        onTap = {
            guard let id = $0?.id else { return }
            if selection.wrappedValue.contains(id) {
                selection.wrappedValue.remove(id)
            } else {
                selection.wrappedValue.insert(id)
            }
        }
    }

    var body: some View {
        HStack(spacing: Size.small) {
            if showsAll {
                chip("All", nil)
            }
            ForEach(domains) {
                domain in

                chip(domain.title, domain)
            }
        }
    }

    private func chip(_ title: String, _ domain: Domain?) -> some View {
        let selected = isSelected(domain)

        return Button {
            withAnimation(Motion.fade) {
                onTap(domain)
            }
        } label: {
            Text(title)
                .font(.manropeMedium(Font.bodySmall))
                .foregroundStyle(selected ? Color.surface : Color.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
                .frame(height: isFieldMode ? Size.fieldTarget : Size.tapTarget)
                .bordered(selected ? Color.accent : fill, Radius.tile)
        }
    }
}
