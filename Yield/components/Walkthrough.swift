import SwiftUI

nonisolated struct TourAnchorKey: PreferenceKey {
    static var defaultValue: [String: Anchor<CGRect>] { [:] }

    static func reduce(
        value: inout [String: Anchor<CGRect>],
        nextValue: () -> [String: Anchor<CGRect>]
    ) {
        value.merge(nextValue()) { _, new in new }
    }
}

extension View {
    func tourAnchor(_ id: String) -> some View {
        anchorPreference(
            key: TourAnchorKey.self,
            value: .bounds
        ) { [id: $0] }
    }
}

struct WalkStep {
    let target: String?
    let title: String
    let text: String
    var opensMenu = false
}

let walkSteps: [WalkStep] = [
    WalkStep(
        target: nil,
        title: "Welcome to Yield",
        text: "Keep track of your spots and what you find there. You'll explore with sample data first, then start fresh"
    ),
    WalkStep(
        target: "Today",
        title: "Today",
        text: "What you found this time last year, spots near you and what's likely this week"
    ),
    WalkStep(
        target: "Insights",
        title: "Insights",
        text: "Your best spots, a season map and your almanac"
    ),
    WalkStep(
        target: "Library",
        title: "Library",
        text: "Look up species, their season near you and their lookalikes"
    ),
    WalkStep(
        target: "You",
        title: "You",
        text: "Field mode, units, reminders and backups"
    ),
    WalkStep(
        target: "plus",
        title: "Quick actions",
        text: "The plus button opens a second menu for when you're out"
    ),
    WalkStep(
        target: "Entry",
        title: "Entry",
        text: "Log what you found, or that you checked and found nothing",
        opensMenu: true
    ),
    WalkStep(
        target: "Map",
        title: "Map",
        text: "Pin spots and see them offline",
        opensMenu: true
    ),
    WalkStep(
        target: "Identify",
        title: "Identify",
        text: "Get possible matches from a photo or a sound",
        opensMenu: true
    ),
    WalkStep(
        target: "Trip",
        title: "Trip",
        text: "Record your route and everything you log along the way",
        opensMenu: true
    )
]

private nonisolated struct CutoutShape: Shape {
    var hole: CGRect
    let radius: CGFloat

    var animatableData: CGRect.AnimatableData {
        get { hole.animatableData }
        set { hole.animatableData = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        path.addRoundedRect(
            in: hole,
            cornerSize: CGSize(width: radius, height: radius)
        )
        return path
    }
}

private nonisolated struct PointerShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

struct WalkthroughOverlay: View {
    let index: Int
    let target: CGRect?
    let size: CGSize
    let onNext: () -> Void
    let onSkip: () -> Void

    private let pointer = CGSize(width: 16, height: 8)

    private var step: WalkStep { walkSteps[index] }

    var body: some View {
        let hole = target?.insetBy(
            dx: Size.extraSmall,
            dy: -Size.extraSmall
        ) ?? CGRect(
            x: size.width / 2,
            y: size.height,
            width: 0,
            height: 0
        )
        let width = min(300, size.width - Size.pagePadding * 2)
        let x = min(
            max(hole.midX - width / 2, Size.pagePadding),
            size.width - width - Size.pagePadding
        )

        ZStack(alignment: .topLeading) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture {}

            CutoutShape(hole: hole, radius: Radius.tile)
                .fill(Color.overlayStrong, style: FillStyle(eoFill: true))
                .allowsHitTesting(false)

            if target == nil {
                card
                    .frame(width: width)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                RoundedRectangle(cornerRadius: Radius.tile)
                    .strokeBorder(Color.onImage, lineWidth: 2)
                    .frame(width: hole.width, height: hole.height)
                    .offset(x: hole.minX, y: hole.minY)
                    .allowsHitTesting(false)

                VStack(alignment: .leading, spacing: 0) {
                    card
                    PointerShape()
                        .fill(Color.surface)
                        .frame(width: pointer.width, height: pointer.height)
                        .offset(
                            x: min(max(hole.midX - x - pointer.width / 2, Radius.card),
                            width - Radius.card - pointer.width)
                        )
                }
                .frame(
                    width: width,
                    height: max(hole.minY - Size.extraSmall, 0),
                    alignment: .bottom
                )
                .offset(x: x)
            }
        }
        .animation(Motion.panel, value: index)
        .accessibilityAddTraits(.isModal)
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: Size.small) {
            Text("\(index + 1) of \(walkSteps.count)")
                .font(.manropeRegular(Font.label))
                .monospacedDigit()
                .foregroundStyle(Color.textSecondary)
            Text(step.title)
                .font(.besleyMedium(Font.subtitle))
                .foregroundStyle(Color.textPrimary)
            Text(step.text)
                .font(.manropeRegular(Font.body))
                .foregroundStyle(Color.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: Size.small) {
                CustomButton("Skip", isOutlined: true, action: onSkip)
                CustomButton(index == walkSteps.count - 1 ? "Try it" : "Next", action: onNext)
            }
        }
        .padding(Size.large)
        .frame(maxWidth: .infinity, alignment: .leading)
        .bordered(.surface, Radius.card)
    }
}
