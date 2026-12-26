import SwiftUI


struct NavBar: View {
    @State private var logMenuOpened = false
    @State private var logItemsVisible = false
    
    @Binding var currentTab: String
    var forcesMenu = false
    
    let onAction: (String) -> Void

    var body: some View {
        HStack(alignment: .bottom, spacing: 0) {
            slot("calendar", "Today", "square.and.pencil", "Entry")
            slot("chart.xyaxis.line", "Insights", "map", "Map")
            logButton
            slot("text.book.closed", "Library", "camera", "Identify")
            slot("person.crop.circle", "You", "figure.walk", "Trip")
        }
        .padding(.top, Size.small)
        .background {
            ZStack(alignment: .topLeading) {
                Color.surface
                HStack {
                    Spacer()
                    Circle()
                        .fill(Color.accent)
                        .frame(width: Size.navButton, height: Size.navButton)
                        .scaleEffect(logMenuOpened ? 7 : 1)
                    Spacer()
                }
                .padding(.top, Size.small)
            }
            .allowsHitTesting(false)
            .clipped()
            .ignoresSafeArea(edges: .bottom)
        }
        .onChange(of: forcesMenu, initial: true) {
            if forcesMenu != logMenuOpened {
                toggleLogMenu()
            }
        }
    }
    
    // MARK: Content

    private func slot(_ tabSymbol: String, _ tabTitle: String, _ actionSymbol: String, _ actionTitle: String) -> some View {
        ZStack {
            tabButton(tabSymbol, tabTitle)
                .tourAnchor(tabTitle)
                .opacity(logMenuOpened ? 0 : 1)
                .allowsHitTesting(!logMenuOpened)
                .animation(
                    logMenuOpened ? Motion.fastFade : Motion.fade.delay(0.25),
                    value: logMenuOpened
                )

            menuButton(actionSymbol, actionTitle)
                .tourAnchor(actionTitle)
                .opacity(logItemsVisible ? 1 : 0)
                .allowsHitTesting(logItemsVisible)
        }
        .frame(maxWidth: .infinity)
    }

    private func tabButton(_ symbol: String, _ title: String) -> some View {
        let isSelected = currentTab == title
        return Button {
            currentTab = title
        } label: {
            VStack(spacing: Size.extraSmall) {
                Image(systemName: symbol)
                    .symbolVariant(isSelected ? .fill : .none)
                    .font(.system(size: Size.iconNav))
                    .frame(height: Size.iconBox)
                Text(title)
                    .font(.manropeMedium(Font.label))
            }
            .foregroundStyle(isSelected ? Color.accent : Color.textSecondary)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
    }

    private func menuButton(_ symbol: String, _ title: String) -> some View {
        Button {
            toggleLogMenu()
            onAction(title)
        } label: {
            VStack(spacing: Size.extraSmall
            ) {
                Image(systemName: symbol)
                    .font(.system(size: Size.iconNav))
                    .frame(height: Size.iconBox)
                Text(title)
                    .font(.manropeMedium(Font.label))
            }
            .foregroundStyle(Color.surface)
            .opacity(
                ["Entry", "Map", "Identify", "Trip"]
                    .contains(currentTab) && currentTab != title ? 0.45 : 1
            )
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
    }

    private var logButton: some View {
        Button {
            toggleLogMenu()
        } label: {
            Image(systemName: "plus")
                .font(.system(size: Size.iconFeature, weight: .semibold))
                .rotationEffect(.degrees(logMenuOpened ? 135 : 0))
                .animation(Motion.spring, value: logMenuOpened)
                .foregroundStyle(Color.surface)
                .frame(width: Size.navButton, height: Size.navButton)
                .background(
                    Circle()
                        .fill(Color.accent)
                        .strokeBorder(Color.surface, lineWidth: 4)
                )
                .shadow(
                    color: logMenuOpened ? Color.textSecondary : Color.clear,
                    radius: 4,
                    y: 2
                )
        }
        .tourAnchor("plus")
        .frame(maxWidth: .infinity)
    }

    private func toggleLogMenu() {
        if logMenuOpened {
            withAnimation(Motion.fastFade) {
                logItemsVisible = false
            }
            withAnimation(Motion.spring.delay(0.1)) {
                logMenuOpened = false
            }
        } else {
            withAnimation(Motion.spring) {
                logMenuOpened = true
            }
            withAnimation(Motion.fade.delay(0.3)) {
                logItemsVisible = true
            }
        }
    }
}
