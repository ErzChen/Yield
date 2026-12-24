import Foundation

private func csvField(_ text: String) -> String {
    "\"" + text.replacingOccurrences(of: "\"", with: "\"\"") + "\""
}

private func csv(_ rows: [[String]]) -> String {
    rows.map { $0.map(csvField).joined(separator: ",") }
        .joined(separator: "\r\n")
}

private func xml(_ text: String) -> String {
    text.replacingOccurrences(of: "&", with: "&amp;")
        .replacingOccurrences(of: "<", with: "&lt;")
        .replacingOccurrences(of: ">", with: "&gt;")
}

private func dayText(_ date: Date) -> String {
    date.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day())
}

private func gpx(spots: [Spot], trips: [[TripPoint]]) -> String {
    let waypoints = spots.map {
        "<wpt lat=\"\($0.latitude)\" lon=\"\($0.longitude)\"><name>\(xml($0.name))</name></wpt>"
    }
    let tracks = trips.filter { !$0.isEmpty }.map { points in
        let body = points.map {
            "<trkpt lat=\"\($0.latitude)\" lon=\"\($0.longitude)\"><time>\($0.time.ISO8601Format())</time></trkpt>"
        }
        return "<trk><trkseg>\n" + body.joined(separator: "\n") + "\n</trkseg></trk>"
    }

    return """
    <?xml version="1.0" encoding="UTF-8"?>
    <gpx version="1.1" creator="Yield" xmlns="http://www.topografix.com/GPX/1/1">
    \((waypoints + tracks).joined(separator: "\n"))
    </gpx>
    """
}

func makeExportFiles(
    spots: [Spot],
    finds: [Find],
    checks: [Checked]
) async throws -> [URL] {
    var trips: [[TripPoint]] = []
    for trip in try await UserDatabase.shared.fetchPastTrips() {
        if let id = trip.id {
            trips.append(try await UserDatabase.shared.fetchTripPoints(tripId: id))
        }
    }

    let names = Dictionary(uniqueKeysWithValues: spots.compactMap {
        spot in
        
        spot.id.map { ($0, spot.name) }
    })

    let spotRows = [[
        "id",
        "name",
        "latitude",
        "longitude",
        "created"
    ]] + spots.map { [
            String($0.id ?? 0),
            $0.name,
            String($0.latitude),
            String($0.longitude),
            dayText($0.createdAt)
    ] }
    
    let findRows = [[
        "date",
        "spot_id",
        "spot",
        "species_id",
        "species",
        "domain",
        "amount"
    ]] + finds.map { [
        dayText($0.day),
        String($0.spotId),
        names[$0.spotId] ?? "",
        String($0.speciesId),
        $0.speciesName,
        $0.speciesDomain,
        String($0.amount)
    ]}
    
    let checkRows = [[
        "date",
        "spot_id",
        "spot",
        "domain"
    ]] + checks.map { [
        dayText($0.day),
        String($0.spotId),
        names[$0.spotId] ?? "",
        $0.domain
    ] }

    let files = [
        ("yield-spots.csv", csv(spotRows)),
        ("yield-finds.csv", csv(findRows)),
        ("yield-checked.csv", csv(checkRows)),
        ("yield.gpx", gpx(spots: spots, trips: trips))
    ]

    return try files.map { name, text in
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }
}
