import SwiftUI

struct PopupClose {
    fileprivate let run: (@escaping () -> Void) -> Void

    func callAsFunction(then action: @escaping () -> Void = {}) {
        run(action)
    }
}

struct PopupModal<Content: View>: View {
    private let spacing: CGFloat
    private let onCancel: () -> Void
    private let onClosed: () -> Void
    private let content: (PopupClose) -> Content

    @State private var appeared = false
    @State private var isClosing = false

    init(
        spacing: CGFloat = Size.large,
        onCancel: @escaping () -> Void = {},
        onClosed: @escaping () -> Void = {},
        @ViewBuilder content: @escaping (PopupClose) -> Content
    ) {
        self.spacing = spacing
        self.onCancel = onCancel
        self.onClosed = onClosed
        self.content = content
    }

    var body: some View {
        ZStack {
            Color.overlay
                .ignoresSafeArea()
                .opacity(appeared ? 1 : 0)
                .onTapGesture { close(then: onCancel) }

            VStack(alignment: .leading, spacing: spacing) {
                content(PopupClose(run: close))
            }
            .padding(Size.extraLarge)
            .frame(maxWidth: Size.popupMaxWidth)
            .bordered(.surface, Radius.card)
            .appShadow()
            .padding(Size.extraExtraLarge)
            .scaleEffect(appeared ? 1 : 0.96)
            .opacity(appeared ? 1 : 0)
        }
        .onAppear {
            withAnimation(Motion.fade) {
                appeared = true
            }
        }
    }

    private func close(then action: @escaping () -> Void) {
        guard !isClosing else {
            return
        }
        isClosing = true
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
        withAnimation(Motion.fastFade) {
            appeared = false
        }
        Task {
            try? await Task.sleep(for: .milliseconds(150))
            action()
            onClosed()
        }
    }
}

func withoutAnimation(_ action: () -> Void) {
    var transaction = Transaction()
    transaction.disablesAnimations = true
    withTransaction(transaction, action)
}
