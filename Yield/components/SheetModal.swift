import SwiftUI

struct SheetModal<Content: View, Footer: View>: View {
    let onClose: () -> Void
    let content: Content
    let footer: Footer

    @State private var dragOffset: CGFloat = 0

    init(
        onClose: @escaping () -> Void,
        @ViewBuilder content: () -> Content,
        @ViewBuilder footer: () -> Footer
    ) {
        self.onClose = onClose
        self.content = content()
        self.footer = footer()
    }
    
    private var dismissGesture: some Gesture {
        DragGesture(coordinateSpace: .global)
            .onChanged {
                value in
                
                dragOffset = max(0, value.translation.height)
            }
            .onEnded {
                value in
                
                let closed = value.translation.height > 100
                    || value.predictedEndTranslation.height > 200

                if closed {
                    onClose()
                } else {
                    withAnimation(Motion.panel) {
                        dragOffset = 0
                    }
                }
            }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Spacer()
                Capsule()
                    .fill(Color.handle)
                    .frame(width: Size.handleWidth, height: Size.extraSmall)
                Spacer()
            }
            .padding(.vertical, Size.medium)
            .contentShape(Rectangle())

            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            footer
                .padding(.top, Size.medium)
                .padding(.bottom, Size.extraLarge)
        }
        .padding(.horizontal, Size.extraLarge)
        .background(
            RoundedRectangle(cornerRadius: Radius.card)
                .fill(Color.surface)
        )
        .frame(maxWidth: .infinity, maxHeight: Size.spotModalMaxHeight, alignment: .bottom)
        .appShadow()
        .offset(y: dragOffset)
        .padding(Size.pagePadding)
        .gesture(dismissGesture)
        .transition(.move(edge: .bottom))
    }
}


extension SheetModal where Footer == EmptyView {
    init(onClose: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.init(onClose: onClose, content: content, footer: { EmptyView() })
    }
}
