import SwiftUI

struct LastYearFind: Identifiable {
    let spot: Spot
    let speciesId: Int
    let name: String
    let lastDay: Date
    let days: Int
    let total: Int

    var id: String { "\(speciesId)-\(spot.id ?? 0)" }
}

func lastYearFinds(
    finds: [Find],
    spots: [Spot],
    today: Date = Demo.now
) -> [LastYearFind] {
    let calendar = Calendar.current
    let start = calendar.startOfDay(for: today)

    guard
        let anchor = calendar.date(byAdding: .year, value: -1, to: start),
        let from = calendar.date(byAdding: .day, value: -3, to: anchor),
        let to = calendar.date(byAdding: .day, value: 3, to: anchor),
        let weekAgo = calendar.date(byAdding: .day, value: -6, to: start)
    else {
        return []
    }

    let thenFinds = finds.filter { $0.day >= from && $0.day <= to }
    let recent = finds.filter { $0.day >= weekAgo }

    return spots.flatMap {
        spot -> [LastYearFind] in

        let atSpot = thenFinds.filter { $0.spotId == spot.id }

        return Dictionary(grouping: atSpot, by: \.speciesId).compactMap {
            speciesId, group -> LastYearFind? in

            let foundAgain = recent.contains {
                $0.spotId == spot.id && $0.speciesId == speciesId
            }
            guard
                !foundAgain,
                let latest = group.max(by: { $0.day < $1.day })
            else {
                return nil
            }

            return LastYearFind(
                spot: spot,
                speciesId: speciesId,
                name: latest.speciesName,
                lastDay: latest.day,
                days: Set(group.map(\.day)).count,
                total: group.reduce(0) { $0 + $1.amount }
            )
        }
        .sorted {
            if $0.total != $1.total { return $0.total > $1.total }
            return $0.name < $1.name
        }
    }
}

struct LastYearNudge: View {
    @Environment(SpotStore.self) private var store
    @Environment(LocationManager.self) private var location

    @State private var photoURLs: [Int: String] = [:]

    private let limit = 3

    var body: some View {
        let items = Array(
            lastYearFinds(
                finds: store.finds,
                spots: store.spotsByDistance(from: location.coordinate)
            )
            .prefix(limit)
        )

        if !items.isEmpty {
            VStack(alignment: .leading, spacing: Size.small) {
                Text("This week last year")
                    .font(.besleyMedium(Font.heading))
                    .foregroundStyle(Color.textPrimary)

                ForEach(items) {
                    item in

                    NavigationLink {
                        SpotPage(spot: item.spot)
                    } label: {
                        row(item)
                    }
                }
            }
            .cardStyle()
            .task(id: items.map(\.speciesId)) {
                for item in items {
                    let summary = await SpeciesDatabase.shared.summary(item.speciesId)
                    photoURLs[item.speciesId] = summary?.url
                }
            }
        }
    }

    private func row(_ item: LastYearFind) -> some View {
        let date = item.lastDay.formatted(.dateTime.month(.abbreviated).day())
        let detail = item.days == 1
            ? "\(item.total) on \(date)"
            : "\(item.total) over \(item.days) days"

        return HStack(spacing: Size.medium) {
            SpeciesPhoto(speciesId: item.speciesId, urlString: photoURLs[item.speciesId])
                .frame(width: Size.speciesThumb, height: Size.speciesThumb)
                .clipShape(RoundedRectangle(cornerRadius: Radius.tile))
            VStack(alignment: .leading, spacing: 0) {
                Text("You found \(item.name)")
                    .font(.besleyMedium(Font.body))
                    .foregroundStyle(Color.textPrimary)
                    .multilineTextAlignment(.leading)
                Text("\(item.spot.name), \(detail)")
                    .font(.manropeRegular(Font.label))
                    .foregroundStyle(Color.textSecondary)
                    .lineLimit(1)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: Size.iconInline))
                .foregroundStyle(Color.textSecondary)
        }
        .padding(Size.small)
        .bordered(.background, Radius.tile)
    }
}
