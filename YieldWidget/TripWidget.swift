import ActivityKit
import WidgetKit
import SwiftUI

@main
struct TripLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TripAttributes.self) {
            context in
            
            VStack(spacing: Size.small) {
                HStack {
                    TripTimer(start: context.attributes.startedAt)
                    Spacer()
                    EndTripLink()
                }
                TripDetails(state: context.state)
            }
            .padding(Size.medium)
            .dynamicTypeSize(...DynamicTypeSize.large)
            .activityBackgroundTint(Color.background)
            .widgetURL(TripAction.open.url)
        } dynamicIsland: {
            context in
            
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    TripTimer(start: context.attributes.startedAt)
                        .environment(\.colorScheme, .dark)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    EndTripLink()
                        .environment(\.colorScheme, .dark)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    TripDetails(state: context.state)
                        .environment(\.colorScheme, .dark)
                        .dynamicTypeSize(...DynamicTypeSize.large)
                }
            } compactLeading: {
                Image(systemName: "figure.walk")
                    .foregroundStyle(Color.islandAccent)
            } compactTrailing: {
                Text(
                    timerInterval: context.attributes.startedAt...Date.distantFuture,
                    countsDown: false
                )
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: Size.islandTimerWidth)
                .minimumScaleFactor(0.7)
            } minimal: {
                Image(systemName: "figure.walk")
                    .foregroundStyle(Color.islandAccent)
            }
            .widgetURL(TripAction.open.url)
        }
    }
}

struct TripTimer: View {
    let start: Date

    var body: some View {
        Text(start, style: .timer)
            .font(.manropeBold(Font.title))
            .monospacedDigit()
            .foregroundStyle(Color.textPrimary)
    }
}

struct EndTripLink: View {
    var body: some View {
        Link(destination: TripAction.end.url) {
            Text("End trip")
                .font(.manropeBold(Font.bodySmall))
                .foregroundStyle(Color.failure)
        }
    }
}

struct TripDetails: View {
    let state: TripAttributes.ContentState

    private var distance: String {
        Measurement(value: state.meters, unit: UnitLength.meters)
            .formatted(.measurement(width: .abbreviated, usage: .road))
    }

    var body: some View {
        VStack(spacing: Size.small) {
            HStack {
                stat(distance, "Distance")
                stat("\(state.spots)", "Spots")
                stat("\(state.finds)", "Finds")
            }
            HStack(spacing: Size.small) {
                button("Log", "square.and.pencil", .log)
                button("Pin", "mappin", .pin)
                button("Camera", "camera", .camera)
            }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 0) {
            Text(value)
                .font(.manropeBold(Font.body))
                .foregroundStyle(Color.textPrimary)
            Text(label)
                .font(.manropeRegular(Font.caption))
                .foregroundStyle(Color.textSecondary)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity)
    }

    private func button(
        _ title: String,
        _ symbol: String,
        _ action: TripAction
    ) -> some View {
        Link(destination: action.url) {
            Label(title, systemImage: symbol)
                .font(.manropeBold(Font.bodySmall))
                .foregroundStyle(Color.surface)
                .frame(maxWidth: .infinity, minHeight: Size.activityButton)
                .background(Color.accent, in: RoundedRectangle(cornerRadius: Radius.tile))
        }
    }
}
