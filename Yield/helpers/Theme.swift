import SwiftUI

extension Color {
    enum Palette {
        enum Light {
            static let tan: Color = Color(red: 234/255, green: 225/255, blue: 212/255)
            static let beige: Color = Color(red: 247/255, green: 246/255, blue: 241/255)
            static let lightBrown: Color = Color(red: 204/255, green: 165/255, blue: 121/255)
            static let brown: Color = Color(red: 149/255, green: 91/255, blue: 48/255)
            static let darkBrown: Color = Color(red: 72/255, green: 54/255, blue: 42/255)
            static let black: Color = Color(red: 30/255, green: 21/255, blue: 14/255)
            static let green: Color = Color(red: 48/255, green: 90/255, blue: 52/255)
            static let darkGreen: Color = Color(red: 65/255, green: 81/255, blue: 54/255)
            static let red: Color = Color(red: 168/255, green: 58/255, blue: 44/255)
        }

        enum Dark {
            static let black: Color = Color(red: 27/255, green: 21/255, blue: 17/255)
            static let darkBrown: Color = Color(red: 43/255, green: 35/255, blue: 28/255)
            static let cream: Color = Color(red: 241/255, green: 235/255, blue: 224/255)
            static let lightGreen: Color = Color(red: 138/255, green: 162/255, blue: 126/255)
            static let green: Color = Color(red: 125/255, green: 168/255, blue: 124/255)
            static let lightRed: Color = Color(red: 226/255, green: 124/255, blue: 108/255)
            static let lightBrown: Color = Color(red: 212/255, green: 154/255, blue: 104/255)
        }
    }
    
    static let background = Color(
        light: Palette.Light.tan,
        dark: Palette.Dark.black
    )
    static let surface = Color(
        light: Palette.Light.beige,
        dark: Palette.Dark.darkBrown
    )
    static let textPrimary = Color(
        light: Palette.Light.darkBrown,
        dark: Palette.Dark.cream
    )
    static let textSecondary: Color = textPrimary.opacity(0.78)
    static let accent = Color(
        light: Palette.Light.darkGreen,
        dark: Palette.Dark.lightGreen
    )
    static let border: Color = Palette.Light.lightBrown.opacity(0.35)
    static let success = Color(
        light: Palette.Light.green,
        dark: Palette.Dark.green
    )
    static let failure = Color(
        light: Palette.Light.red,
        dark: Palette.Dark.lightRed
    )
    static let warning = Color(
        light: Palette.Light.brown,
        dark: Palette.Dark.lightBrown
    )
    static let overlay: Color = Palette.Light.black.opacity(0.5)
    static let overlayStrong: Color = Palette.Light.black.opacity(0.75)
    static let onImage: Color = Palette.Light.beige
    static let shadowColor = Color(
        light: Palette.Light.darkBrown.opacity(0.1),
        dark: Palette.Light.black.opacity(0.35)
    )
    static let chartBar = Color(
        light: Palette.Light.brown.opacity(0.6),
        dark: Palette.Light.lightBrown.opacity(0.6)
    )
    static let handle = Color(
        light: Palette.Light.brown.opacity(0.6),
        dark: Palette.Light.lightBrown.opacity(0.5)
    )
    static let gridLine: Color = textPrimary.opacity(0.15)
    static let gridLineStrong: Color = textPrimary.opacity(0.38)
    static let islandAccent: Color = Palette.Dark.lightGreen
    static let activityBackground: Color = Palette.Dark.black

    // Tiers
    static let abundant = Color(
        light: Palette.Light.green,
        dark: Palette.Dark.green
    )
    static let common = Color(
        light: Palette.Light.green.opacity(0.5),
        dark: Palette.Dark.green.opacity(0.5)
    )
    static let fairlyCommon = Color(
        light: Palette.Light.lightBrown,
        dark: Palette.Dark.lightBrown
    )
    static let uncommon = Color(
        light: Palette.Light.brown,
        dark: Palette.Light.lightBrown.opacity(0.75)
    )
}

extension Color {
    init(light: Color, dark: Color) {
        let lightColor = UIColor(light)
        let darkColor = UIColor(dark)
        self.init(uiColor: UIColor { @Sendable traits in
            traits.userInterfaceStyle == .dark ? darkColor : lightColor
        })
    }
}

struct CardModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(Size.large)
            .frame(maxWidth: .infinity)
            .bordered(.surface, Radius.card)
    }
}

struct BorderedModifier: ViewModifier {
    let fill: Color
    let radius: CGFloat
    
    func body(content: Content) -> some View {
        content
            .background(fill)
            .clipShape(RoundedRectangle(cornerRadius: radius))
            .overlay {
                RoundedRectangle(cornerRadius: radius).strokeBorder(Color.border, lineWidth: 1)
            }
    }
}

struct FadeInModifier: ViewModifier {
    @State private var isVisible = false

    func body(content: Content) -> some View {
        content
            .opacity(isVisible ? 1 : 0)
            .onAppear {
                withAnimation(Motion.fade) {
                    isVisible = true
                }
            }
    }
}

extension View {
    func appShadow() -> some View {
        shadow(color: Color.shadowColor, radius: 8, y: 3)
    }
    
    func cardStyle() -> some View {
        self.modifier(CardModifier())
    }
    
    func bordered(_ fill: Color, _ radius: CGFloat) -> some View {
        modifier(BorderedModifier(fill: fill, radius: radius))
    }
    
    func fadeIn() -> some View {
        modifier(FadeInModifier())
    }
}

extension AnyTransition {
    static var listRow: AnyTransition {
        .move(edge: .top).combined(with: .opacity)
    }
}

extension Font {
    static func besleyRegular(_ size: CGFloat) -> Font {
        .custom("Besley-Regular", size: size)
    }
    static func besleyMedium(_ size: CGFloat) -> Font {
        .custom("Besley-Medium", size: size)
    }
    static func besleyBold(_ size: CGFloat) -> Font {
        .custom("Besley-Bold", size: size)
    }
    static func manropeRegular(_ size: CGFloat) -> Font {
        .custom("Manrope-Regular", size: size)
    }
    static func manropeMedium(_ size: CGFloat) -> Font {
        .custom("Manrope-Medium", size: size)
    }
    static func manropeBold(_ size: CGFloat) -> Font {
        .custom("Manrope-Bold", size: size)
    }
    
    static let caption: CGFloat = 11
    static let label: CGFloat = 12
    static let bodySmall: CGFloat = 14
    static let body: CGFloat = 16
    static let heading: CGFloat = 18
    static let subtitle: CGFloat = 20
    static let title: CGFloat = 24
    static let display: CGFloat = 28
    static let splash: CGFloat = 48
}

enum Size {
    // Fixed
    static let extraSmall: CGFloat = 4
    static let small: CGFloat = 8
    static let medium: CGFloat = 12
    static let large: CGFloat = 16
    static let extraLarge: CGFloat = 20
    static let extraExtraLarge: CGFloat = 24
    static let fieldTarget: CGFloat = 60
    
    // General
    static let barWidth: CGFloat = 120
    static let popupMaxWidth: CGFloat = 420
    static let stepperFieldWidth: CGFloat = 72
    static let pagePadding: CGFloat = large
    static let handleWidth: CGFloat = 56
    static let iconBox: CGFloat = 28
    
    // Icons
    static let iconInline: CGFloat = 16
    static let iconNav: CGFloat = 20
    static let iconFeature: CGFloat = 24
    static let tapTarget: CGFloat = 44
    
    // Nav Bar
    static let navButton: CGFloat = 64
    
    // Today Tab
    static let conditionsMinHeight: CGFloat = 80
    static let conditionsValueMinHeight: CGFloat = 32
    
    // Insights Tab
    static let labelWidth: CGFloat = 96
    static let cellHeight: CGFloat = 24
    
    // Library Tab
    static let domainHeight: CGFloat = 180
    static let detailImage: CGFloat = 260
    static let chart: CGFloat = 140
    static let lookalikeThumb: CGFloat = 72
    
    // Entry Tab
    static let dropdownMaxHeight: CGFloat = 220
    
    // Map Tab
    static let speciesThumb: CGFloat = 48
    static let findSheetHeight: CGFloat = 320
    static let logButtonWidth: CGFloat = 80
    static let amountColumn: CGFloat = 44
    static let scoreColumn: CGFloat = 44
    static let ringSize: CGFloat = 52
    static let ringInset: CGFloat = 8
    static let barHeight: CGFloat = 8
    static let dayDot: CGFloat = 8
    static let spotModalMaxHeight: CGFloat = 300
    
    // Identify Tab
    static let shutter: CGFloat = 72
    static let photoThumb: CGFloat = 64
    static let compareImage: CGFloat = 220
    static let emptyGraphic: CGFloat = 120
    
    // Live Activity
    static let activityButton: CGFloat = 36
    static let islandTimerWidth: CGFloat = 56
}

enum Motion {
    static let spring = Animation.spring(duration: 0.4, bounce: 0)
    static let fastSpring = Animation.spring(duration: 0.1, bounce: 0)
    static let fastFade = Animation.easeOut(duration: 0.15)
    static let fade = Animation.easeOut(duration: 0.2)
    static let panel = Animation.spring(duration: 0.35)
}

enum Radius {
    static let card: CGFloat = 20
    static let tile: CGFloat = 12
}
