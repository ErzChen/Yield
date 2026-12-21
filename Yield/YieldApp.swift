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
    @Environment(LocationManager.self) private var location
    @Environment(SpotStore.self) private var store
    @Environment(BannerCenter.self) private var banners
    
    @State private var currentTab = "Entry"
    @State private var isKeyboardVisible = false

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch currentTab {
                case "Today": TodayTab()
                case "Insights" : InsightsTab()
                case "Library": LibraryTab()
                case "You": YouTab()
                case "Entry": EntryTab()
                case "Map": MapTab()
                case "Identify": IdentifyTab()
                default: TodayTab()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if !isKeyboardVisible {
                NavBar(currentTab: $currentTab, onAction: {
                    title in

                    currentTab = title
                })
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
        .animation(Motion.panel, value: banners.current?.id)
        .background(Color.background)
        .task {
            #if DEBUG
            checkReliability()
            #endif
            location.start()
            await store.load()  
            #if DEBUG
            if Debug.loadSampleData, let coordinate = location.coordinate {
                await addSampleData(to: store, at: coordinate)
            }
            let counts = findDaysByMonth(visits: store.visits, finds: store.finds)
            for row in counts.sorted(by: { ($0.month, $0.domain) < ($1.month, $1.domain) }) {
                print(row.month, row.domain, row.days)
            }
            #endif
        }
    }
}

#Preview {
    RootView()
        .environment(LocationManager())
        .environment(SpotStore())
        .environment(BannerCenter())
}
