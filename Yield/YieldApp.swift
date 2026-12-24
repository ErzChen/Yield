import SwiftUI

@main
struct YieldApp: App {
    @State private var location = LocationManager()
    @State private var store = SpotStore()
    @State private var banners = BannerCenter()
    @State private var isShowingSplash = true
    @State private var widgetAction: TripAction?
    
    var body: some Scene {
        WindowGroup {
            Group {
                if isShowingSplash {
                    SplashScreen()
                        .onAppear {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                withAnimation {
                                    isShowingSplash = false
                                }
                            }
                        }
                } else {
                    RootView(widgetAction: $widgetAction)
                        .environment(location)
                        .environment(store)
                        .environment(banners)
                }
            }
            .onOpenURL { widgetAction = TripAction(url: $0) }
        }
    }
}

struct RootView: View {
    @Binding var widgetAction: TripAction?

    @AppStorage("fieldMode") private var fieldMode = false
    @AppStorage("fieldModeOnTrips") private var fieldModeOnTrips = true
    @AppStorage("appearance") private var appearance: Appearance = .auto
    
    @Environment(\.scenePhase) private var scenePhase
    @Environment(LocationManager.self) private var location
    @Environment(SpotStore.self) private var store
    @Environment(BannerCenter.self) private var banners
    
    @State private var currentTab = "Entry"
    @State private var isKeyboardVisible = false
    @State private var pinRequested = false
    
    var isFieldMode: Bool {
        return store.activeTrip != nil && fieldModeOnTrips || fieldMode
    }

    private func route(_ action: TripAction?) {
        switch action {
        case .camera:
            currentTab = "Identify"
        case .pin:
            pinRequested = true
            currentTab = "Map"
        case .open, .start, .log, .end:
            currentTab = "Trip"
            return 
        case nil:
            return
        }
        widgetAction = nil
    }

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch currentTab {
                case "Today": TodayTab(onTrip: { currentTab = "Trip" })
                case "Insights" : InsightsTab()
                case "Library": LibraryTab()
                case "You": YouTab()
                case "Entry": EntryTab()
                case "Map": MapTab(
                    startsPinning: pinRequested,
                    onPinStarted: { pinRequested = false }
                )
                case "Identify": IdentifyTab()
                case "Trip": TripTab(
                    action: $widgetAction,
                    onCamera: { currentTab = "Identify" },
                    onPin: {
                        pinRequested = true
                        currentTab = "Map"
                    }
                )
                default: TodayTab(onTrip: { currentTab = "Trip" })
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if !isKeyboardVisible {
                NavBar(currentTab: $currentTab, onAction: {
                    title in

                    currentTab = title
                })
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
            }
        }
        .overlay(alignment: .top) {
            if let banner = banners.current {
                BannerView(banner: banner)
                    .padding(Size.pagePadding)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) {
            _ in

            isKeyboardVisible = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) {
            _ in

            isKeyboardVisible = false
        }
        .onChange(of: store.activeTrip?.id) {
            location.setRecording(store.activeTrip != nil)
        }
        .onChange(of: scenePhase) {
            if scenePhase == .active && store.isLoaded {
                store.syncSeasonReminders()
            }
        }
        .onChange(of: store.isLoaded) {
            store.syncSeasonReminders()
        }
        .onChange(of: store.finds.count + store.checks.count) {
            store.syncSeasonReminders()
        }
        .onChange(of: store.activeTrip?.id) {
            let enabled = UserDefaults.standard.object(
                forKey: Reminders.tripKey
            ) as? Bool ?? true
            
            guard store.activeTrip != nil, enabled else {
                return
            }
            
            Task {
                if await Reminders.requestPermission() {
                    store.syncTripReminders()
                }
            }
        }
        .task {
            location.onLocation = { point in
                Task { await store.addPoint(point) }
            }
            location.start()
            if !store.isLoaded {
                await store.load()
            }
        }
        .task(id: store.isLoaded && location.coordinate != nil) {
            #if DEBUG
            if Debug.loadSampleData, store.isLoaded, let coordinate = location.coordinate {
                await addSampleData(to: store, at: coordinate)
            }
            #endif
        }
        .onChange(of: widgetAction, initial: true) {
            route(widgetAction)
        }
        .animation(Motion.panel, value: banners.current?.id)
        .background(Color.background)
        .environment(\.isFieldMode, isFieldMode)
        .dynamicTypeSize(isFieldMode ? DynamicTypeSize.xxLarge... : DynamicTypeSize.xSmall...)
        .preferredColorScheme(appearance.colorScheme)
        .task(id: store.activeTrip?.id) {
            while !Task.isCancelled, store.activeTrip != nil {
                if let end = store.abandonedTripEnd(), await store.endTrip(at: end) != nil {
                    banners.show("Trip ended automatically", style: .info)
                }
                try? await Task.sleep(for: .seconds(60))
            }
        }
    }
}

#Preview {
    RootView(widgetAction: .constant(nil))
        .environment(LocationManager())
        .environment(SpotStore())
        .environment(BannerCenter())
}
