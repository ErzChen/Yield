import SwiftUI

nonisolated enum IDSettings {
    static let strictKey = "strictMatching"

    static var isStrict: Bool {
        UserDefaults.standard.bool(forKey: strictKey)
    }

    static var cutoff: Float {
        isStrict ? 0.5 : 0.3
    }
}

struct YouTab: View {
    @Environment(SpotStore.self) private var store
    
    @AppStorage(Reminders.seasonKey) private var seasonReminders = true
    @AppStorage(Reminders.tripKey) private var tripReminders = true
    @AppStorage("fieldMode") private var fieldMode = false
    @AppStorage("fieldModeOnTrips") private var fieldModeOnTrips = true
    @AppStorage("appearance") private var appearance: Appearance = .auto
    @AppStorage(Units.key) private var units: Units = .auto
    @AppStorage(IDSettings.strictKey) private var isStrict = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Size.large) {
                    Text("You")
                        .font(.besleyBold(Font.title))
                        .foregroundStyle(Color.textPrimary)
                    
                    VStack(alignment: .leading, spacing: Size.medium) {
                        Text("Field mode")
                            .font(.besleyMedium(Font.heading))
                            .foregroundStyle(Color.textPrimary)
                        Toggle("Always on", isOn: $fieldMode)
                        Toggle("On during trips", isOn: $fieldModeOnTrips)
                    }
                    .font(.manropeRegular(Font.body))
                    .foregroundStyle(Color.textPrimary)
                    .tint(Color.accent)
                    .cardStyle()
                    
                    VStack(alignment: .leading, spacing: Size.medium) {
                        Text("Appearance")
                            .font(.besleyMedium(Font.heading))
                            .foregroundStyle(Color.textPrimary)
                        Picker("Appearance", selection: $appearance) {
                            ForEach(Appearance.allCases, id: \.self) { option in
                                Text(option.rawValue)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                    .cardStyle()
                    
                    VStack(alignment: .leading, spacing: Size.medium) {
                        Text("Units")
                            .font(.besleyMedium(Font.heading))
                            .foregroundStyle(Color.textPrimary)
                        Picker("Units", selection: $units) {
                            ForEach(Units.allCases, id: \.self) { option in
                                Text(option.rawValue)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                    .cardStyle()
                    .onChange(of: units) {
                        store.syncLiveActivity()
                    }
                    
                    VStack(alignment: .leading, spacing: Size.medium) {
                        Text("Notifications")
                            .font(.besleyMedium(Font.heading))
                            .foregroundStyle(Color.textPrimary)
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
                    
                    VStack(alignment: .leading, spacing: Size.medium) {
                        Text("Identification")
                            .font(.besleyMedium(Font.heading))
                            .foregroundStyle(Color.textPrimary)
                        VStack(alignment: .leading, spacing: Size.small) {
                            Toggle("Strict matching", isOn: $isStrict)
                            Text("Shows one match, and only when the model scores it at 50% or higher")
                                .font(.manropeRegular(Font.bodySmall))
                                .foregroundStyle(Color.textSecondary)
                        }
                        .font(.manropeRegular(Font.body))
                        .foregroundStyle(Color.textPrimary)
                        .tint(Color.accent)
                        .cardStyle()

                    }
                    
                    NavigationLink {
                        AboutPage()
                    } label: {
                        HStack {
                            Text("About and credits")
                                .font(.besleyMedium(Font.heading))
                                .foregroundStyle(Color.textPrimary)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: Size.iconInline))
                                .foregroundStyle(Color.textSecondary)
                        }
                        .cardStyle()
                    }
                }
                .padding(Size.pagePadding)
            }
            .scrollIndicators(.hidden)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.background)
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}
