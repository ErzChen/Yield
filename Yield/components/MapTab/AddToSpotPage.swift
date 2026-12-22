import SwiftUI

struct AddToSpotPage: View {
    @Environment(SpotStore.self) private var store
    @Environment(LocationManager.self) private var location
    @Environment(BannerCenter.self) private var banners

    let species: SpeciesSummary
    let onSaved: () -> Void

    @State private var amount = 1
    @State private var isSaving = false
    @State private var spotToConfirm: Spot?
    @State private var mapFind: DraftFind?
    @State private var savedOnMap = false

    private var sortedSpots: [Spot] {
        guard let coordinate = location.coordinate else {
            return store.spots
        }
        return nearestSpots(store.spots, to: coordinate, limit: store.spots.count)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Size.large) {
                Text("Add to a spot")
                    .font(.besleyMedium(Font.title))
                    .foregroundStyle(Color.textPrimary)

                SpeciesRowCard(species: species)

                HStack {
                    Text("Amount")
                        .font(.manropeRegular(Font.body))
                        .foregroundStyle(Color.textSecondary)
                    Spacer()
                    AmountStepper(amount: $amount)
                }

                CustomButton("Choose on map") {
                    mapFind = DraftFind(species: species, amount: amount)
                }
                
                VStack(alignment: .leading, spacing: Size.small) {
                    Text("Nearby spots")
                        .font(.besleyMedium(Font.heading))
                        .foregroundStyle(Color.textPrimary)
                    ForEach(sortedSpots) {
                        spot in
                        
                        Button {
                            spotToConfirm = spot
                        } label: {
                            SpotsRow(spot: spot)
                        }
                        .disabled(isSaving)
                    }
                }
            }
            .padding(.horizontal, Size.pagePadding)
            .padding(.bottom, Size.pagePadding)
        }
        .background(Color.background)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            DismissButton()
        }
        .overlay {
            if let spot = spotToConfirm {
                FindAlert(
                    find: DraftFind(species: species, amount: amount),
                    spotName: spot.name,
                    onAdd: {
                        spotToConfirm = nil
                        Task { await log(to: spot) }
                    },
                    onCancel: { spotToConfirm = nil }
                )
            }
        }
        .fullScreenCover(item: $mapFind, onDismiss: {
            if savedOnMap {
                onSaved()
            }
        }) {
            find in
            
            MapTab(find: find) {
                savedOnMap = true
            }
        }
    }

    private func log(to spot: Spot) async {
        guard !isSaving else { return }
        isSaving = true
        let saved = await store.logFind(species, amount: amount, to: spot)
        isSaving = false
        banners.show(saved ? "Visit saved" : "Save failed", style: saved ? .success : .failure)
        if saved {
            onSaved()
        }
    }
}
