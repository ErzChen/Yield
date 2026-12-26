import SwiftUI

enum TutorialStep: CaseIterable {
    case spot, log, check, seasonMap, photo, sound, almanac, expect, library, teach, pin, trip, replay, settings, field

    var title: String {
        switch self {
        case .spot: return "Open Forest Trail"
        case .log: return "Log a morel"
        case .check: return "Log an empty visit"
        case .seasonMap: return "Read the season map"
        case .sound: return "Identify a sound"
        case .photo: return "Identify a photo"
        case .almanac: return "Open your almanac"
        case .expect: return "See this month"
        case .library: return "Look up a species"
        case .teach: return "Teach me a spot"
        case .pin: return "Pin a new spot"
        case .trip: return "Record a trip"
        case .replay: return "Replay a trip"
        case .settings: return "Choose your preferences"
        case .field: return "Try field mode"
        }
    }

    var hint: String {
        switch self {
        case .spot: return "On Today, see This week last year, then tap the morel to see how reliable the spot is"
        case .log: return "Tap +, Entry, add American Yellow Morel at Forest Trail and save. Its reminder on Today should clear"
        case .check: return "Tap +, Entry, choose Checked, nothing, pick what you looked for and save. Empty visits are also import to a spots reliability"
        case .seasonMap: return "Open Insights and tap a square in Season map"
        case .sound: return "Tap +, Identify, Sound, then try an example"
        case .photo: return "Tap +, Identify, Photo, example, then Identify"
        case .almanac: return "Open Insights, then Your almanac"
        case .expect: return "On Today, open the Expect in card at the bottom"
        case .library: return "Open Library and tap any species"
        case .teach: return "Tap +, Map, tap an empty area, then Teach me this spot"
        case .pin: return "Tap Pin spot, or Drop Pin on the map"
        case .trip: return "Tap +, Trip, start a trip, then end it"
        case .replay: return "Tap Replay on a trip summary. Past trips are on the Trip tab"
        case .settings: return "Open You to find units, reminders and backups"
        case .field: return "On You, turn on Always on under Field mode for bigger buttons and text"
        }
    }
}

@Observable
final class Tutorial {
    static let shared = Tutorial()

    private(set) var done: Set<TutorialStep> = []
    var isExpanded = false

    var next: TutorialStep? {
        TutorialStep.allCases.first { !done.contains($0) }
    }

    func complete(_ step: TutorialStep) {
        guard Demo.isOn else {
            return
        }
        done.insert(step)
        if next == nil {
            isExpanded = true
        }
    }

    func reset() {
        done = []
        isExpanded = false
    }
}

extension View {
    func completes(_ step: TutorialStep) -> some View {
        onAppear { Tutorial.shared.complete(step) }
    }
}

struct TutorialCard: View {
    let onStartFresh: () -> Void

    @State private var showsAll = false
    @State private var position = CGSize.zero
    @GestureState private var drag = CGSize.zero

    private let tutorial = Tutorial.shared

    var body: some View {
        if Demo.isOn {
            VStack {
                if tutorial.isExpanded {
                    expanded
                } else {
                    pill
                }
            }
            .offset(
                x: position.width + drag.width,
                y: position.height + drag.height
            )
            .highPriorityGesture(
                DragGesture(coordinateSpace: .global)
                    .updating($drag) {
                        value, state, _ in
                        
                        state = value.translation
                    }
                    .onEnded {
                        value in
                        
                        position.width += value.translation.width
                        position.height += value.translation.height
                    }
            )
        }
    }

    private var expanded: some View {
        VStack(alignment: .leading, spacing: Size.small) {
            header

            if let next = tutorial.next {
                Text(next.title)
                    .font(.manropeBold(Font.body))
                    .foregroundStyle(Color.textPrimary)
                Text(next.hint)
                    .font(.manropeRegular(Font.bodySmall))
                    .foregroundStyle(Color.textSecondary)
            } else {
                Text("You've seen all of Yield")
                    .font(.manropeBold(Font.body))
                    .foregroundStyle(Color.textPrimary)
                Text("The sample data goes away and your own log starts empty")
                    .font(.manropeRegular(Font.bodySmall))
                    .foregroundStyle(Color.textSecondary)
                CustomButton("Start fresh", action: onStartFresh)
            }

            if showsAll {
                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), alignment: .leading),
                        GridItem(.flexible(), alignment: .leading)
                    ],
                    alignment: .leading,
                    spacing: Size.small
                ) {
                    ForEach(TutorialStep.allCases, id: \.self) {
                        step in
                        
                        row(step)
                    }
                }
            }

            textButton(showsAll ? "Hide steps" : "Show all steps") {
                withAnimation(Motion.panel) { showsAll.toggle() }
            }

            if tutorial.next != nil {
                textButton("End tour and start fresh", action: onStartFresh)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private var header: some View {
        HStack {
            Text("Tour, \(tutorial.done.count) of \(TutorialStep.allCases.count)")
                .font(.besleyMedium(Font.heading))
                .foregroundStyle(Color.textPrimary)
                .monospacedDigit()
            Spacer()
            Button {
                tutorial.isExpanded = false
            } label: {
                Image(systemName: "chevron.up")
                    .font(.system(size: Size.iconInline, weight: .semibold))
                    .foregroundStyle(Color.textSecondary)
                    .frame(width: Size.tapTarget, height: Size.tapTarget)
                    .contentShape(Rectangle())
            }
        }
    }

    private func textButton(
        _ title: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.manropeBold(Font.bodySmall))
                .foregroundStyle(Color.accent)
                .frame(maxWidth: .infinity, minHeight: Size.tapTarget)
                .contentShape(Rectangle())
        }
    }

    private func row(_ step: TutorialStep) -> some View {
        let isDone = tutorial.done.contains(step)

        return HStack(spacing: Size.extraSmall) {
            Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(isDone ? Color.accent : Color.textSecondary)
            Text(step.title)
                .foregroundStyle(Color.textPrimary)
        }
        .font(.manropeRegular(Font.label))
    }

    private var pill: some View {
        Button {
            withAnimation(Motion.panel) { tutorial.isExpanded = true }
        } label: {
            Text("Tour \(tutorial.done.count)/\(TutorialStep.allCases.count)")
                .font(.manropeBold(Font.bodySmall))
                .monospacedDigit()
                .foregroundStyle(Color.textPrimary)
                .padding(.horizontal, Size.large)
                .frame(height: Size.tapTarget)
                .bordered(.surface, Radius.card)
                .appShadow()
        }
    }
}
