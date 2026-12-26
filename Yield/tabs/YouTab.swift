import SwiftUI
import UniformTypeIdentifiers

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
    @AppStorage("tripRetentionDays") private var retention = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Size.large) {
                    Text("You")
                        .font(.besleyBold(Font.title))
                        .foregroundStyle(Color.textPrimary)
                    
                    if !Demo.isOn {
                        CustomButton("Replay the tour next launch", isOutlined: true) {
                            UserDefaults.standard.set(false, forKey: "skipWelcome")
                        }
                    }
                    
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
                            ForEach(Appearance.allCases, id: \.self) {
                                option in
                                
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
                            ForEach(Units.allCases, id: \.self) {
                                option in
                                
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
                    
                    VStack(alignment: .leading, spacing: Size.medium) {
                        Text("Auto-delete trips")
                            .font(.besleyMedium(Font.heading))
                            .foregroundStyle(Color.textPrimary)
                        Picker("Auto-delete trips", selection: $retention) {
                            Text("Never").tag(0)
                            Text("90 days").tag(90)
                            Text("1 year").tag(365)
                        }
                        .pickerStyle(.segmented)
                        Text("Older trips are removed when Yield next opens. Finds are kept")
                            .font(.manropeRegular(Font.bodySmall))
                            .foregroundStyle(Color.textSecondary)
                    }
                    .cardStyle()

                    DataCard()
                    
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
            .completes(.settings)
            .onChange(of: fieldMode) {
                if fieldMode {
                    Tutorial.shared.complete(.field)
                }
            }
            .scrollIndicators(.hidden)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.background)
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

private struct PendingBackup: Identifiable {
    let id = UUID()
    let data: BackupData
}

private struct DataCard: View {
    @Environment(SpotStore.self) private var store
    @Environment(BannerCenter.self) private var banners

    @State private var exportFiles: [URL] = []
    @State private var document: BackupDocument?
    @State private var isSavingBackup = false
    @State private var isPickingBackup = false
    @State private var pending: PendingBackup?
    @State private var revision = 0

    private var backupName: String {
        "yield-backup-" + Date.now.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Size.medium) {
            Text("Your data")
                .font(.besleyMedium(Font.heading))
                .foregroundStyle(Color.textPrimary)

            Text("Exports and backups include the exact locations of your spots and trips, and aren't encrypted")
                .font(.manropeRegular(Font.bodySmall))
                .foregroundStyle(Color.textSecondary)

            CustomButton("Back up", action: backUp)

            CustomButton("Import backup", color: Color.textPrimary) {
                if store.activeTrip == nil {
                    isPickingBackup = true
                } else {
                    banners.show("End your trip first", style: .info)
                }
            }

            .fileImporter(isPresented: $isPickingBackup, allowedContentTypes: [.json]) { result in
                if case .success(let url) = result {
                    read(url)
                }
            }

            if !exportFiles.isEmpty {
                ShareLink(items: exportFiles) {
                    Text("Export CSV and GPX")
                        .font(.manropeBold(Font.body))
                        .foregroundStyle(Color.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: Size.tapTarget)
                        .bordered(.background, Radius.tile)
                }
            }
        }
        .cardStyle()
        .task(id: "\(store.isLoaded)-\(revision)") {
            do {
                exportFiles = try await makeExportFiles(spots: store.spots, finds: store.finds, checks: store.checks)
            } catch {
                print("Export error:", error)
                banners.show("Couldn't prepare export", style: .failure)
            }
        }
        .fileExporter(
            isPresented: $isSavingBackup,
            document: document,
            contentType: .json,
            defaultFilename: backupName
        ) {
            result in
            
            switch result {
            case .success:
                banners.show("Backup saved")
            case .failure(let error):
                print("Backup error:", error)
                banners.show("Backup failed", style: .failure)
            }
        }
        .fullScreenCover(item: $pending) { item in
            confirmPopup(item.data)
                .presentationBackground(.clear)
        }
    }

    private func confirmPopup(_ backup: BackupData) -> some View {
        PopupModal(onClosed: { withoutAnimation { pending = nil } }) {
            close in
            
            Text("Replace your data?")
                .font(.besleyMedium(Font.subtitle))
                .foregroundStyle(Color.textPrimary)
            Text("This backup from \(backup.createdAt.formatted(date: .abbreviated, time: .omitted)) has \(backup.spots.count) spots. Everything currently in Yield will be deleted.")
                .font(.manropeRegular(Font.body))
                .foregroundStyle(Color.textSecondary)
            HStack(spacing: Size.small) {
                CustomButton("Cancel", isOutlined: true) {
                    close()
                }
                CustomButton("Replace", color: Color.failure) {
                    close { restore(backup) }
                }
            }
        }
    }

    private func backUp() {
        Task {
            do {
                let backup = try await UserDatabase.shared.makeBackup()
                document = BackupDocument(data: try JSONEncoder().encode(backup))
                isSavingBackup = true
            } catch {
                print("Backup error:", error)
                banners.show("Backup failed", style: .failure)
            }
        }
    }

    private func read(_ url: URL) {
        let access = url.startAccessingSecurityScopedResource()
        defer {
            if access { url.stopAccessingSecurityScopedResource() }
        }

        do {
            let backup = try JSONDecoder().decode(BackupData.self, from: Data(contentsOf: url))
            guard backup.version <= BackupData.currentVersion else {
                banners.show("Update Yield to open this backup", style: .failure)
                return
            }
            withoutAnimation {
                pending = PendingBackup(data: backup)
            }
        } catch {
            print("Read error:", error)
            banners.show("Not a Yield backup", style: .failure)
        }
    }

    private func restore(_ backup: BackupData) {
        Task {
            do {
                try await UserDatabase.shared.restore(backup)
                store.phenology = [:]
                await store.load()
                store.syncSeasonReminders()
                revision += 1
                banners.show("Backup restored")
            } catch {
                print("Restore error:", error)
                banners.show("Import failed", style: .failure)
            }
        }
    }
}
