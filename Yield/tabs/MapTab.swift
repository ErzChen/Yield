import SwiftUI
import MapKit

struct SpotDraft: Hashable {
    let name: String
    let latitude: Double
    let longitude: Double

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

struct MapTab: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(LocationManager.self) private var location
    @Environment(SpotStore.self) private var store
    @Environment(BannerCenter.self) private var banners
    
    @State private var newName = ""
    @State private var query = ""
    @State private var pendingCoordinate: CLLocationCoordinate2D?
    @State private var selectedSpot: Spot?
    @State private var addingTo: Spot?
    @State private var logging: Spot?
    @State private var checkingNothing: Spot?
    @State private var openedSpot: Spot?
    @State private var teachingDraft: SpotDraft?
    @State private var spotToConfirm: Spot?
    @State private var spotOpenings = 0
    @State private var pinOpenings = 0
    @State private var isFollowing = true
    @State private var isSaving = false
    @State private var showsSpots = false
    @State private var focus: MapFocus?
    @FocusState private var isSearchFocused: Bool
    
    var find: DraftFind? = nil
    var onSaved: () -> Void = {}
    var startsPinning = false
    var onPinStarted: () -> Void = {}
    
    var body: some View {
        NavigationStack {
            mapView
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(item: $addingTo) {
                    spot in
                    
                    AddFindPage(spotName: spot.name) {
                        species, amount in
                        
                        Task {
                            let saved = await store.addFinds(
                                to: spot,
                                domains: species.domain,
                                finds: [NewFind(
                                    speciesId: species.id,
                                    speciesName: species.common_name,
                                    speciesDomain: species.domain,
                                    amount: amount
                                )]
                            )
                            
                            banners.show(saved ? "Visit saved" : "Save failed", style: saved ? BannerStyle.success : BannerStyle.failure)
                        }
                    }
                }
                .navigationDestination(item: $openedSpot) {
                    spot in
                    
                    SpotPage(spot: spot)
                }
                .navigationDestination(item: $teachingDraft) {
                    draft in
                    
                    TeachSpotPage(
                        name: draft.name,
                        coordinate: draft.coordinate,
                        isSaving: isSaving,
                        onSave: {
                            Task {
                                await saveSpot()
                            }
                        }
                    )
                }
        }
    }
    
    // MARK: Content
    
    private var mapView: some View {
        CustomMap(
            start: location.coordinate,
            isFollowing: $isFollowing,
            spots: showsSpots ? store.spots : [],
            pending: pendingCoordinate,
            showsCircles: find != nil,
            onSelect: selectSpot,
            onTap: placePin,
            focus: focus
        )
        .ignoresSafeArea(edges: .top)
        .overlay(alignment: .bottomTrailing) {
            Button {
                isFollowing = true
            } label: {
                Image(systemName: isFollowing ? "location.fill" : "location")
                    .font(.system(size: Size.iconNav))
                    .foregroundStyle(Color.accent)
                    .frame(width: Size.tapTarget, height: Size.tapTarget)
                    .background(Color.surface, in: Circle())
                    .appShadow()
            }
            .padding(.trailing, Size.extraLarge)
            .padding(.bottom, 88)
        }
        .overlay(alignment: .bottom) {
            if let spot = selectedSpot {
                SpotModal(
                    spot: spot,
                    onClose: closeSpot,
                    onLog: {
                        withAnimation(Motion.panel) {
                            selectedSpot = nil
                            logging = spot
                        }
                    },
                    onOpenSpot: {
                        openedSpot = spot
                    }
                )
                .id("\(spot.id ?? 0)-\(spotOpenings)")
            } else if let spot = logging {
                LogChoiceModal(
                    onFound: {
                        withAnimation(Motion.panel) {
                            logging = nil
                            addingTo = spot
                            selectedSpot = spot
                        }
                    },
                    onNothing: {
                        withAnimation(Motion.panel) {
                            logging = nil
                            checkingNothing = spot
                        }
                    },
                    onCancel: {
                        withAnimation(Motion.panel) {
                            logging = nil
                            selectedSpot = spot
                        }
                    }
                )
            } else if let spot = checkingNothing {
                CheckedNothingModal(
                    isSaving: isSaving,
                    onSave: {
                        domains in
                        
                        Task {
                            await saveNothing(for: spot, domains: domains)
                        }
                    },
                    onCancel: cancelNothing
                )
            } else if pendingCoordinate != nil {
                SaveSpotModal(
                    name: $newName,
                    isSaving: isSaving,
                    onSave: {
                        Task {
                            await saveSpot()
                        }
                    },
                    onCancel: cancelPending,
                    onTeach: {
                        guard let coordinate = pendingCoordinate else {
                            return
                        }
                        teachingDraft = SpotDraft(
                            name: newName.trimmingCharacters(in: .whitespacesAndNewlines),
                            latitude: coordinate.latitude,
                            longitude: coordinate.longitude
                        )
                    }
                )
                .id(pinOpenings)
            } else {
                HStack(alignment: .bottom) {
                    Spacer()
                    Button(action: startPending) {
                        Image(systemName: "mappin")
                            .font(.system(size: Size.iconFeature, weight: .semibold))
                            .foregroundStyle(Color.surface)
                            .padding(Size.medium)
                            .background(Circle().fill(Color.accent).strokeBorder(Color.surface, lineWidth: 2))
                            .appShadow()
                            .padding(Size.extraLarge)
                    }
                }
            }
        }
        .overlay(alignment: .top) {
            VStack(spacing: Size.small) {
                spotSearch
                
                if let find {
                    VStack(alignment: .leading, spacing: Size.small) {
                        HStack {
                            FindSummary(find: find)
                            Button {
                                dismiss()
                            } label: {
                                Image(systemName: "xmark")
                                    .foregroundStyle(Color.textSecondary)
                                    .frame(width: Size.tapTarget, height: Size.tapTarget)
                            }
                        }
                        Text("Tap a spot, or tap the map to pin a new one")
                            .font(.manropeRegular(Font.bodySmall))
                            .foregroundStyle(Color.textSecondary)
                    }
                    .padding(Size.medium)
                    .bordered(.surface, Radius.card)

                    if let banner = banners.current {
                        BannerView(banner: banner)
                    }
                }
            }
            .padding(Size.pagePadding)
        }
        .overlay {
            if let find, let spot = spotToConfirm {
                FindAlert(
                    find: find,
                    spotName: spot.name,
                    onAdd: {
                        spotToConfirm = nil
                        Task { await savePending(to: spot) }
                    },
                    onCancel: { spotToConfirm = nil }
                )
            }
        }
        .task {
            try? await Task.sleep(for: .milliseconds(300))
            showsSpots = true
            if startsPinning {
                onPinStarted()
                startPending()
            }
        }
        .onChange(of: store.spots) {
            if let selected = selectedSpot {
                selectedSpot = store.spots.first { $0.id == selected.id }
            }
        }
        .onChange(of: selectedSpot == nil) {
            if selectedSpot == nil {
                spotOpenings += 1
            }
        }
        .onChange(of: pendingCoordinate == nil) {
            if pendingCoordinate == nil {
                pinOpenings += 1
            }
        }
    }
    
    private var spotSearch: some View {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = store.spots.filter { $0.name.localizedCaseInsensitiveContains(text) }

        return VStack(spacing: Size.small) {
            HStack(spacing: Size.small) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(Color.textSecondary)
                TextField("Search spots", text: $query)
                    .font(.manropeRegular(Font.body))
                    .foregroundStyle(Color.textPrimary)
                    .focused($isSearchFocused)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(Color.textSecondary)
                    }
                }
            }
            .padding(Size.medium)
            .bordered(.surface, Radius.tile)

            if !text.isEmpty {
                VStack(spacing: Size.small) {
                    if matches.isEmpty {
                        Text("No spots found")
                            .font(.manropeRegular(Font.bodySmall))
                            .foregroundStyle(Color.textSecondary)
                            .frame(maxWidth: .infinity)
                    }
                    ForEach(matches.prefix(4)) {
                        spot in

                        Button {
                            openResult(spot)
                        } label: {
                            SpotsRow(spot: spot)
                        }
                    }
                }
                .padding(Size.small)
                .bordered(.surface, Radius.card)
            }
        }
    }
    
    private var Pin: some View {
        Image(systemName: "mappin")
            .font(.system(size: Size.iconInline))
            .foregroundStyle(Color.surface)
            .padding(Size.small)
            .background(Circle().fill(Color.accent).strokeBorder(Color.surface, lineWidth: 2))
            .appShadow()
    }
    
    // MARK: Helpers
    
    private func openResult(_ spot: Spot) {
        query = ""
        isSearchFocused = false
        isFollowing = false
        focus = MapFocus(coordinate: spot.coordinate)
        logging = nil
        checkingNothing = nil
        selectSpot(spot)
    }
    
    private func selectSpot(_ spot: Spot) {
        pendingCoordinate = nil
        if find != nil {
            spotToConfirm = spot
        } else {
            withAnimation(Motion.panel) {
                selectedSpot = spot
            }
        }
    }
    
    private func startPending() {
        guard let coordinate = location.coordinate else {
            return
        }
        if let existing = store.spot(near: coordinate) {
            banners.show("Too close to \(existing.name)", style: .info)
            withAnimation(Motion.panel) {
                selectedSpot = existing
            }
            return
        }
        newName = ""
        withAnimation(Motion.panel) {
            pendingCoordinate = coordinate
        }
    }
    
    private func cancelPending() {
        withAnimation(Motion.panel) {
            pendingCoordinate = nil
        }
        newName = ""
    }
    
    private func closeSpot() {
        withAnimation(Motion.panel) {
            selectedSpot = nil
        }
    }
    
    private func saveSpot() async {
        guard let coordinate = pendingCoordinate, !isSaving else { return }

        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        isSaving = true
        defer { isSaving = false }

        guard let newSpot = await store.add(trimmed.isEmpty ? "Unnamed spot" : trimmed, at: coordinate) else {
            banners.show("Save failed", style: .failure)
            return
        }
        withAnimation(Motion.panel) {
            pendingCoordinate = nil
        }
        newName = ""
        teachingDraft = nil

        if find != nil {
            spotToConfirm = newSpot
        } else {
            banners.show("Spot pinned")
        }
    }
    
    private func cancelNothing() {
        withAnimation(Motion.panel) {
            checkingNothing = nil
        }
    }
    
    private func saveNothing(for spot: Spot, domains: Set<String>) async {
        isSaving = true
        let saved = await store.addFinds(to: spot, domains: domains.sorted().joined(separator: ","), finds: [])
        isSaving = false
        banners.show(saved ? "Visit saved" : "Save failed", style: saved ? BannerStyle.success : BannerStyle.failure)
        if saved {
            withAnimation(Motion.panel) {
                checkingNothing = nil
                selectedSpot = spot
            }
        }
    }
    
    private func placePin(at coordinate: CLLocationCoordinate2D) {
        guard spotToConfirm == nil, logging == nil, checkingNothing == nil else {
            return
        }
        
        if let existing = store.spot(near: coordinate) {
            if find != nil {
                spotToConfirm = existing
            } else {
                withAnimation(Motion.panel) {
                    pendingCoordinate = nil
                    selectedSpot = existing
                }
            }
            return
        }
        
        withAnimation(Motion.panel) {
            selectedSpot = nil
            pendingCoordinate = coordinate
        }
    }

    private func savePending(to spot: Spot) async {
        guard let find else { return }
        let saved = await store.logFind(find.species, amount: find.amount, to: spot)
        banners.show(saved ? "Visit saved" : "Save failed", style: saved ? .success : .failure)
        if saved {
            onSaved()
            dismiss()
        }
    }
}
