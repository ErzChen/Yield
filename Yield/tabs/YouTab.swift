import SwiftUI

struct YouTab: View {
    @Environment(SpotStore.self) private var store
    
    @AppStorage(Reminders.seasonKey) private var seasonReminders = true
    @AppStorage(Reminders.tripKey) private var tripReminders = true
    @AppStorage("fieldMode") private var fieldMode = false
    @AppStorage("fieldModeOnTrips") private var fieldModeOnTrips = true
    @AppStorage("appearance") private var appearance: Appearance = .auto

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Size.large) {
                Text("You")
                    .font(.besleyBold(Font.title))
                    .foregroundStyle(Color.textPrimary)

                VStack(alignment: .leading, spacing: Size.medium) {
                    heading("Field mode")
                    Toggle("Always on", isOn: $fieldMode)
                    Toggle("On during trips", isOn: $fieldModeOnTrips)
                }
                .font(.manropeRegular(Font.body))
                .foregroundStyle(Color.textPrimary)
                .tint(Color.accent)
                .cardStyle()

                VStack(alignment: .leading, spacing: Size.medium) {
                    heading("Appearance")
                    Picker("Appearance", selection: $appearance) {
                        ForEach(Appearance.allCases, id: \.self) { option in
                            Text(option.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                .cardStyle()
                
                VStack(alignment: .leading, spacing: Size.medium) {
                    heading("Notifications")
                    Toggle("Season reminders", isOn: $seasonReminders)
                    Toggle("Trip reminders", isOn: $tripReminders)
                }
                .font(.manropeRegular(Font.body))
                .foregroundStyle(Color.textPrimary)
                .tint(Color.accent)
                .cardStyle()
                .onChange(of: seasonReminders) {
                    Task {
                        if seasonReminders, await !Reminders.requestPermission() {
                            seasonReminders = false
                        }
                        store.syncSeasonReminders()
                    }
                }
                .onChange(of: tripReminders) {
                    Task {
                        if tripReminders, await !Reminders.requestPermission() {
                            tripReminders = false
                        }
                        store.syncTripReminders()
                    }
                }
            }
            .padding(Size.pagePadding)
        }
        .scrollIndicators(.hidden)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func heading(_ title: String) -> some View {
        Text(title)
            .font(.besleyMedium(Font.heading))
            .foregroundStyle(Color.textPrimary)
    }
}
