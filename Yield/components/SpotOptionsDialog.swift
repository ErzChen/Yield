import SwiftUI

struct SpotOptionsDialog: View {
    private enum Step {
        case options, rename, delete
    }

    @Environment(\.dismiss) private var dismiss

    @State private var step = Step.options
    @State private var name: String
    @FocusState private var focused: Bool

    let spotName: String
    let onRename: (String) -> Void
    let onDelete: () -> Void

    init(spotName: String, onRename: @escaping (String) -> Void, onDelete: @escaping () -> Void) {
        self.spotName = spotName
        self.onRename = onRename
        self.onDelete = onDelete
        _name = State(initialValue: spotName)
    }

    private var trimmed: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        PopupModal(onClosed: { withoutAnimation { dismiss() } }) {
            close in
            
            switch step {
            case .options:
                options(close)
            case .rename:
                rename(close)
            case .delete:
                confirmDelete(close)
            }
        }
        .onChange(of: name) {
            name = String(name.prefix(SpotStore.maxNameLength))
        }
    }

    // MARK: Content

    @ViewBuilder
    private func options(_ close: PopupClose) -> some View {
        title(spotName)
        VStack(spacing: Size.small) {
            CustomButton("Rename") {
                step = .rename
            }
            CustomButton("Delete", color: Color.failure) {
                step = .delete
            }
            cancelButton(close)
        }
    }

    @ViewBuilder
    private func rename(_ close: PopupClose) -> some View {
        title("Rename spot")
        TextField("Name this spot", text: $name)
            .font(.manropeRegular(Font.body))
            .foregroundStyle(Color.textPrimary)
            .focused($focused)
            .submitLabel(.done)
            .padding(Size.medium)
            .bordered(.background, Radius.tile)
            .onAppear { focused = true }
        HStack(spacing: Size.small) {
            cancelButton(close)
            CustomButton("Save") {
                let newName = trimmed
                close { onRename(newName) }
            }
            .disabled(trimmed.isEmpty)
            .opacity(trimmed.isEmpty ? 0.4 : 1)
        }
    }

    @ViewBuilder
    private func confirmDelete(_ close: PopupClose) -> some View {
        title("Delete \(spotName)?")
        Text("All its finds and visits are deleted too. This can't be undone")
            .font(.manropeRegular(Font.body))
            .foregroundStyle(Color.textSecondary)
        HStack(spacing: Size.small) {
            cancelButton(close)
            CustomButton("Delete", color: Color.failure) {
                close(then: onDelete)
            }
        }
    }

    private func title(_ text: String) -> some View {
        Text(text)
            .font(.besleyMedium(Font.subtitle))
            .foregroundStyle(Color.textPrimary)
    }

    private func cancelButton(_ close: PopupClose) -> some View {
        Button {
            close()
        } label: {
            Text("Cancel")
                .font(.manropeBold(Font.body))
                .foregroundStyle(Color.textPrimary)
                .frame(maxWidth: .infinity)
                .padding(Size.medium)
                .bordered(.background, Radius.tile)
        }
    }
}
