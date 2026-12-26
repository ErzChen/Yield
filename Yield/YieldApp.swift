import SwiftUI

@main
struct YieldApp: App {
    @AppStorage("skipWelcome") private var skipWelcome = false
    
    @State private var location = LocationManager()
    @State private var store = SpotStore()
    @State private var banners = BannerCenter()
    @State private var isShowingSplash = true
    @State private var widgetAction: TripAction?
    @State private var session = 0
    
    var body: some Scene {
        WindowGroup {
            Group {
                if isShowingSplash {
                    SplashScreen()
                        .onAppear {
                            _ = Connectivity.shared
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                if !skipWelcome {
                                    UserDatabase.useDemoDatabase()
                                    Demo.isOn = true
                                } else {
                                    UserDatabase.deleteDemoDatabase()
                                }
                                withAnimation {
                                    isShowingSplash = false
                                }
                            }
                        }
                } else {
                    RootView(widgetAction: $widgetAction, onFinishTour: finishTour)
                        .id(session)
                        .environment(location)
                        .environment(store)
                        .environment(banners)
                }
            }
            .onOpenURL { widgetAction = TripAction(url: $0) }
        }
    }

    private func finishTour() {
        location.setRecording(false)
        UserDatabase.useRealDatabase()
        Demo.isOn = false
        Tutorial.shared.reset()
        store = SpotStore()
        skipWelcome = true
        session += 1
        banners.show("Your log starts here", style: .info)
    }
}

struct RootView: View {
    @AppStorage("fieldMode") private var fieldMode = false
    @AppStorage("fieldModeOnTrips") private var fieldModeOnTrips = true
    @AppStorage("appearance") private var appearance: Appearance = .auto
    
    @Environment(\.scenePhase) private var scenePhase
    @Environment(LocationManager.self) private var location
    @Environment(SpotStore.self) private var store
    @Environment(BannerCenter.self) private var banners
    
    @State private var currentTab = "Today"
    @State private var isKeyboardVisible = false
    @State private var pinRequested = false
    @State private var walkIndex: Int? = Demo.isOn ? 0 : nil
    
    @Binding var widgetAction: TripAction?
    var onFinishTour: () -> Void = {}
    
    var isFieldMode: Bool {
        return store.activeTrip != nil && fieldModeOnTrips || fieldMode
    }

    private var walkOpensMenu: Bool {
        walkIndex.map { walkSteps[$0].opensMenu } ?? false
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

    private func advanceWalk() {
        guard let index = walkIndex else {
            return
        }
        if index + 1 < walkSteps.count {
            walkIndex = index + 1
        } else {
            endWalk()
        }
    }

    private func endWalk() {
        walkIndex = nil
        currentTab = "Today"
        withAnimation(Motion.panel) {
            Tutorial.shared.isExpanded = true
        }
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
            .overlay(alignment: .topTrailing) {
                if walkIndex == nil {
                    TutorialCard(onStartFresh: onFinishTour)
                        .frame(width: 300, alignment: .trailing)
                        .padding(Size.pagePadding)
                }
            }

            if !isKeyboardVisible {
                NavBar(currentTab: $currentTab, forcesMenu: walkOpensMenu, onAction: {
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
        .overlayPreferenceValue(TourAnchorKey.self) {
            anchors in
            
            if let index = walkIndex {
                GeometryReader {
                    proxy in
                    
                    WalkthroughOverlay(
                        index: index,
                        target: walkSteps[index].target
                            .flatMap { anchors[$0] }
                            .map { proxy[$0] },
                        size: proxy.size,
                        onNext: advanceWalk,
                        onSkip: endWalk
                    )
                }
                .ignoresSafeArea()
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
            
            guard store.activeTrip != nil, enabled, !Demo.isOn else {
                return
            }
            
            Task {
                if await Reminders.requestPermission() {
                    store.syncTripReminders()
                }
            }
        }
        .task {
            location.onLocation = {
                point in
                
                Task {
                    await store.addPoint(point)
                }
            }
            location.start()
            if !store.isLoaded {
                await store.load()
                if Demo.isOn {
                    let coordinate = await location.firstFix()
                    guard !Task.isCancelled, Demo.isOn else {
                        return
                    }
                    await addSampleData(to: store, at: coordinate)
                }
                let coordinate = await location.firstFix()
                await addSampleData(to: store, at: coordinate)
            }
        }
        .onChange(of: widgetAction, initial: true) {
            route(widgetAction)
        }
        .animation(Motion.panel, value: banners.current?.id)
        .background(Color.background)
        .task {
            let days = UserDefaults.standard.integer(forKey: "tripRetentionDays")
            if !Demo.isOn && days > 0 {
                try? await UserDatabase.shared.deleteTrips(olderThan: days)
            }
        }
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
