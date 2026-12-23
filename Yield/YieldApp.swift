import SwiftUI

@main
struct YieldApp: App {
    @State private var location = LocationManager()
    @State private var store = SpotStore()
    @State private var banners = BannerCenter()
    @State private var isShowingSplash = true
    
    var body: some Scene {
        WindowGroup {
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
                RootView()
                    .environment(location)
                    .environment(store)
                    .environment(banners)
            }
        }
    }
}

struct RootView: View {
    @AppStorage("fieldMode") private var fieldMode = false
    @AppStorage("fieldModeOnTrips") private var fieldModeOnTrips = true
    @AppStorage("appearance") private var appearance: Appearance = .auto
    
    @Environment(LocationManager.self) private var location
    @Environment(SpotStore.self) private var store
    @Environment(BannerCenter.self) private var banners
    
    @State private var currentTab = "Entry"
    @State private var isKeyboardVisible = false
    @State private var pinRequested = false
    
    var isFieldMode: Bool {
        return store.activeTrip != nil && fieldModeOnTrips || fieldMode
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
        .onChange(of: location.coordinate?.latitude) {
            #if DEBUG
            if Debug.loadSampleData, let coordinate = location.coordinate {
                Task { await addSampleData(to: store, at: coordinate) }
            }
            #endif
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
    RootView()
        .environment(LocationManager())
        .environment(SpotStore())
        .environment(BannerCenter())
}
