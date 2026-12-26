import SwiftUI
import CoreLocation
import GRDB

struct Domain: Identifiable, Hashable {
    let id: String
    let title: String
    let image: String
    let color: Color
}

let domains: [Domain] = [
    Domain(
        id: "fungi",
        title: "Fungi",
        image: "domain-fungi",
        color: Color.Palette.Light.brown
    ),
    Domain(
        id: "plant",
        title: "Plants",
        image: "domain-plants",
        color: Color.Palette.Light.green
    ),
    Domain(
        id: "animal",
        title: "Animals",
        image: "domain-animals",
        color: Color.Palette.Light.lightBrown
    ),
    Domain(
        id: "fish",
        title: "Fish",
        image: "domain-fish",
        color: Color.Palette.Light.darkBrown
    )
]

func cellId(_ coord: CLLocationCoordinate2D) -> String {
    let y = Int(floor(coord.latitude * 2))
    let x = Int(floor(coord.longitude * 2))
    return "\(y)_\(x)"
}

nonisolated func currentWeek(_ date: Date = Demo.now) -> Int {
    var calendar = Calendar(identifier: .iso8601)
    calendar.timeZone = .current
    return min(max(calendar.component(.weekOfYear, from: date), 1), 52)
}

nonisolated func weeksInMonth(_ date: Date = Demo.now) -> Set<Int> {
    let calendar = Calendar.current
    guard let month = calendar.dateInterval(of: .month, for: date) else {
        return [currentWeek(date)]
    }

    var weeks: Set<Int> = []
    var day = month.start
    while day < month.end {
        if calendar.component(.weekday, from: day) == 5 {
            weeks.insert(currentWeek(day))
        }
        guard let next = calendar.date(byAdding: .day, value: 1, to: day) else {
            break
        }
        day = next
    }
    return weeks
}

// MARK: Packed seasonality
struct WeekPoint {
    let week: Int
    let nObs: Int
    let share: Double
}

nonisolated enum SeasonBlob {
    static func decode(_ data: Data) -> [WeekPoint] {
        let bytes = [UInt8](data)
        guard bytes.count >= 7 else {
            return []
        }

        var mask: UInt64 = 0
        for i in 0..<7 {
            mask |= UInt64(bytes[i]) << UInt64(8 * i)
        }

        var pos = 7
        func varint() -> Int? {
            var result = 0
            var shift = 0
            while pos < bytes.count && shift < 63 {
                let b = bytes[pos]
                pos += 1
                result |= Int(b & 0x7F) << shift
                if b < 0x80 {
                    return result
                }
                shift += 7
            }
            return nil
        }

        var out: [WeekPoint] = []
        for week in 1...52 where (mask >> UInt64(week - 1)) & 1 == 1 {
            guard let n = varint(), let s = varint() else {
                break
            }
            out.append(WeekPoint(week: week, nObs: n, share: Double(s) / 100_000))
        }
        return out
    }

    static func phenology(_ points: [WeekPoint]) -> [Int: Double] {
        guard let peak = points.map(\.share).max(), peak > 0 else {
            return [:]
        }
        return Dictionary(uniqueKeysWithValues: points.map { ($0.week, $0.share / peak) })
    }
}

// MARK: Setup
final class SpeciesDatabase {
    static let shared = SpeciesDatabase()
    static let maxRadius = 2
    
    private let queue: DatabaseQueue?
    
    private init() {
        guard let path = Bundle.main.path(forResource: "reference", ofType: "sqlite") else {
            print("reference.sqlite is not in the bundle")
            queue = nil
            return
        }
        var config = Configuration()
        config.readonly = true
        queue = try? DatabaseQueue(path: path, configuration: config)
    }
}

// MARK: Today Tab
nonisolated struct LikelySpecies: Identifiable {
    let species: SpeciesSummary
    let phenology: Double
    let score: Double
    var years = 0

    var id: Int { species.id }

    var timing: String {
        if phenology >= 0.75 {
            return "Near peak"
        }
        return phenology >= 0.4 ? "In season" : "Off peak"
    }
}

extension SpeciesDatabase {
    func fetchLikely(
        _ coordinate: CLLocationCoordinate2D,
        _ weeks: Set<Int> = [currentWeek()],
        _ minObs: Int = 5
    ) async -> [LikelySpecies] {
        guard let queue else {
            return []
        }

        let cell = cellId(coordinate)

        do {
            return try await queue.read {
                db in

                let rows = try Row.fetchAll(db, sql: """
                    SELECT s.id, s.common_name, s.sci_name, s.domain, i.url, p.d
                    FROM season_packed p
                    JOIN species s ON s.id = p.species_id
                    LEFT JOIN species_image i ON i.species_id = s.id AND i.position = 0
                    WHERE p.cell_id = ?
                """, arguments: [cell])

                let scored = rows.compactMap {
                    row -> LikelySpecies? in

                    let data: Data = row["d"]
                    let points = SeasonBlob.decode(data)
                    let inRange = points.filter { weeks.contains($0.week) }
                    let observations = inRange.reduce(0) { $0 + $1.nObs }

                    guard
                        let peak = points.map(\.share).max(),
                        let best = inRange.map(\.share).max(),
                        best > 0,
                        observations >= minObs
                    else {
                        return nil
                    }

                    let phenology = best / peak
                    let share = inRange.reduce(0) { $0 + $1.share } / Double(weeks.count)
                    let n = Double(observations)

                    return LikelySpecies(
                        species: SpeciesSummary(
                            id: row["id"],
                            common_name: row["common_name"],
                            sci_name: row["sci_name"],
                            domain: row["domain"],
                            url: row["url"]
                        ),
                        phenology: phenology,
                        score: phenology * share * (n / (n + 10))
                    )
                }

                return scored.sorted { $0.score > $1.score }
            }
        } catch {
            print("Database read error:", error)
            return []
        }
    }
}

// MARK: Library Tab
nonisolated struct SpeciesSummary: Identifiable, FetchableRecord, Decodable, Hashable {
    let id: Int
    let common_name: String
    let sci_name: String
    let domain: String
    let url: String?
}

struct SpeciesImage: Identifiable, FetchableRecord, Decodable {
    var id: String { url }
    let position: Int
    let url: String
    let attribution: String?
    let license: String?
}

enum EdibilityCategory: String {
    case edible = "Edible"
    case edibleWithPrep = "Edible with preparation"
    case notRecommended = "Not recommended"
    case toxic = "Toxic"
    case deadly = "Deadly"

    var color: Color {
        switch self {
        case .edible:
            return Color.success
        case .edibleWithPrep, .notRecommended:
            return Color.warning
        case .toxic, .deadly:
            return Color.failure
        }
    }
    
    var symbol: String {
        switch self {
        case .edible: return "fork.knife"
        case .edibleWithPrep: return "frying.pan.fill"
        case .notRecommended: return "exclamationmark.circle.fill"
        case .toxic: return "exclamationmark.triangle.fill"
        case .deadly: return "xmark.octagon.fill"
        }
    }
}

struct Edibility {
    let category: EdibilityCategory
    let sentence: String
}

struct Lookalike: Identifiable {
    let id = UUID()
    let isDangerous: Bool
    let commonName: String
    let sciName: String
    var summary: SpeciesSummary?

    var displayName: String {
        summary?.common_name ?? commonName
    }

    var displaySciName: String {
        summary?.sci_name ?? sciName
    }
}

struct CuratedRow: FetchableRecord, Decodable {
    let description: String?
    let habitat: String?
    let lookalikes: String?
    let edibility: String?
    let is_invasive: Bool?
}

struct SpeciesInfo {
    let description: String?
    let habitat: String?
    let lookalikes: [Lookalike]
    let edibility: Edibility?
    let isInvasive: Bool?
}

struct WeekLevel: Identifiable {
    var id: Int { week }
    let week: Int
    let phenology: Double
    let observations: Int
}

struct SeasonCurve {
    let levels: [WeekLevel]
    let radius: Int
    let totalObs: Int
}

func cellIds(_ coord: CLLocationCoordinate2D, _ radius: Int) -> [String] {
    let y = Int(floor(coord.latitude * 2))
    let x = Int(floor(coord.longitude * 2))
    
    var ids: [String] = []
    for dy in -radius...radius {
        for dx in -radius...radius {
            ids.append("\(y + dy)_\(x + dx)")
        }
    }
    return ids
}

extension SpeciesDatabase {
    func search(
        _ text: String,
        _ domain: String? = nil,
        _ limit: Int = 10,
        _ offset: Int = 0,
        _ nearCells: [String]? = nil
    ) async -> [SpeciesSummary] {
        guard let queue else {
            return []
        }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        
        do {
            return try await queue.read {
                db in
                
                var statement = """
                    SELECT s.id, s.common_name, s.sci_name, s.domain, i.url
                    FROM species s
                    LEFT JOIN species_image i ON i.species_id = s.id AND i.position = 0
                """
                var args: [any DatabaseValueConvertible] = []
                var clauses: [String] = []
                if !trimmed.isEmpty {
                    guard let pattern = FTS5Pattern(matchingAllPrefixesIn: trimmed) else {
                        return []
                    }
                    statement += " JOIN species_fts ON species_fts.rowid = s.id"
                    clauses.append("species_fts MATCH ?")
                    args.append(pattern)
                }
                if let domain {
                    clauses.append("s.domain = ?")
                    args.append(domain)
                }
                if let nearCells, !nearCells.isEmpty {
                    clauses.append("""
                        EXISTS (SELECT 1 FROM season_packed se
                                WHERE se.species_id = s.id
                                AND se.cell_id IN (\(databaseQuestionMarks(count: nearCells.count))))
                        """)
                    for cell in nearCells {
                        args.append(cell)
                    }
                }
                if !clauses.isEmpty {
                    statement += " WHERE " + clauses.joined(separator: " AND ")
                }
                statement += trimmed.isEmpty
                    ? " ORDER BY s.common_name COLLATE NOCASE, s.id"
                    : " ORDER BY rank"
                statement += " LIMIT ? OFFSET ?"
                args.append(limit)
                args.append(offset)
                
                return try SpeciesSummary.fetchAll(db, sql: statement, arguments: StatementArguments(args))
            }
        } catch {
            print("Search error:", error)
            return []
        }
    }
    
    func images(_ speciesId: Int) async -> [SpeciesImage] {
        guard let queue else {
            return []
        }
        do {
            return (try await queue.read {
                db in
                
                try SpeciesImage.fetchAll(db, sql: """
                    SELECT position, url, attribution, license 
                    FROM species_image 
                    WHERE species_id = ? ORDER BY position LIMIT 3
                """, arguments: [speciesId])
            })
        } catch {
            print("Image fetch error:", error)
            return []
        }
    }
    
    func info(_ speciesId: Int) async -> SpeciesInfo? {
        guard let queue else {
            return nil
        }
        do {
            let row = try await queue.read {
                db in
                
                try CuratedRow.fetchOne(db, sql: """
                    SELECT description, habitat, lookalikes, edibility, is_invasive
                    FROM curated 
                    WHERE species_id = ?
                """, arguments: [speciesId])
            }
            
            guard let row else {
                return nil
            }
            
            var lookalikes: [Lookalike] = []
            
            if let text = row.lookalikes {
                for raw in text.components(separatedBy: "; ") {
                    var entry = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                    if entry.isEmpty {
                        continue
                    }

                    var isDangerous = false
                    if entry.hasPrefix("DANGEROUS - ") {
                        isDangerous = true
                        entry = String(entry.dropFirst("DANGEROUS - ".count))
                    }

                    if let opening = entry.firstIndex(of: "("),
                       let closing = entry[opening...].firstIndex(of: ")") {
                        lookalikes.append(Lookalike(
                            isDangerous: isDangerous,
                            commonName: entry[..<opening].trimmingCharacters(in: .whitespaces),
                            sciName: String(entry[entry.index(after: opening)..<closing]),
                            summary: nil
                        ))
                    }
                }

                let sciNames = lookalikes.map(\.sciName).filter { !$0.isEmpty }

                if !sciNames.isEmpty {
                    let matches = (
                        try? await queue.read {
                            db in
                            
                            try SpeciesSummary.fetchAll(db, sql: """
                                SELECT s.id, s.common_name, s.sci_name, s.domain, i.url
                                FROM species s
                                LEFT JOIN species_image i ON i.species_id = s.id AND i.position = 0
                                WHERE s.sci_name COLLATE NOCASE IN (\(databaseQuestionMarks(count: sciNames.count)))
                            """, arguments: StatementArguments(sciNames))
                        }
                    ) ?? []

                    let summaryByName = Dictionary(
                        matches.map {
                            ($0.sci_name.lowercased(), $0)
                        },
                        uniquingKeysWith: {
                            first, _ in first
                        }
                    )

                    for index in lookalikes.indices {
                        lookalikes[index].summary = summaryByName[lookalikes[index].sciName.lowercased()]
                    }
                }
            }
            
            var edibility: Edibility?
            
            if let text = row.edibility {
                let parts = text.split(separator: "|", maxSplits: 1)
                    .map {
                        $0.trimmingCharacters(in: .whitespacesAndNewlines)
                    }
                
                if parts.count == 2, let category = EdibilityCategory(rawValue: parts[0]) {
                    edibility = Edibility(category: category, sentence: parts[1])
                } else {
                    print("Incorrectly formatted edibility for species \(speciesId):", text)
                }
            }
            
            return SpeciesInfo(
                description: row.description,
                habitat: row.habitat,
                lookalikes: lookalikes, edibility: edibility,
                isInvasive: row.is_invasive
            )
        } catch {
            print("Info fetch error:", error)
            return nil
        }
    }
    
    func seasonCurve(
        _ speciesID: Int,
        _ coordinate: CLLocationCoordinate2D,
        _ minObs: Int = 10,
        _ maxRadius: Int = 2
    ) async -> SeasonCurve {
        guard let queue else {
            return SeasonCurve(levels: [], radius: 0, totalObs: 0)
        }
        
        var best = SeasonCurve(levels: [], radius: 0, totalObs: 0)

        for radius in 0...maxRadius {
            let cells = cellIds(coordinate, radius)
            do {
                let rows = try await queue.read {
                    db -> [WeekLevel] in
                    
                    let blobs = try Data.fetchAll(db, sql: """
                        SELECT d FROM season_packed
                        WHERE species_id = ?
                          AND cell_id IN (\(databaseQuestionMarks(count: cells.count)))
                    """, arguments: StatementArguments([speciesID] + cells))
                    
                    var weighted: [Int: Double] = [:]
                    var counts: [Int: Int] = [:]
                    
                    for blob in blobs {
                        let points = SeasonBlob.decode(blob)
                        let phenology = SeasonBlob.phenology(points)
                        for point in points where point.nObs > 0 {
                            weighted[point.week, default: 0] += (phenology[point.week] ?? 0) * Double(point.nObs)
                            counts[point.week, default: 0] += point.nObs
                        }
                    }
                    
                    return counts.keys.sorted().map {
                        week in
                        
                        WeekLevel(
                            week: week,
                            phenology: (weighted[week] ?? 0) / Double(counts[week] ?? 1),
                            observations: counts[week] ?? 0
                        )
                    }
                }
                
                var total = 0
                for row in rows {
                    total += row.observations
                }
                best = SeasonCurve(levels: rows, radius: radius, totalObs: total)
                if total >= minObs {
                    return best
                }
            } catch {
                print("Curve fetch error:", error)
                return best
            }
        }
        return best
    }
    
    func speciesCounts() async -> [String: Int] {
        guard let queue else {
            return [:]
        }
        do {
            return try await queue.read { db in
                let rows = try Row.fetchAll(db, sql: """
                    SELECT domain, COUNT(*) AS total
                    FROM species
                    GROUP BY domain
                """)
                var counts: [String: Int] = [:]
                for row in rows {
                    let domain: String = row["domain"]
                    counts[domain] = row["total"]
                }
                return counts
            }
        } catch {
            print("Count error:", error)
            return [:]
        }
    }
}

// MARK: Identify Tab
extension SpeciesDatabase {
    func summary(_ id: Int) async -> SpeciesSummary? {
        guard let queue else {
            return nil
        }
        return try? await queue.read {
            db in

            try SpeciesSummary.fetchOne(db, sql: """
                SELECT s.id, s.common_name, s.sci_name, s.domain, i.url
                FROM species s
                LEFT JOIN species_image i ON i.species_id = s.id AND i.position = 0
                WHERE s.id = ?
            """, arguments: [id])
        }
    }
}

// MARK: Teach me this spot
nonisolated enum Tier: String {
    case abundant = "Abundant"
    case common = "Common"
    case fairlyCommon = "Fairly common"
    case uncommon = "Uncommon"
    
    @MainActor var color: Color {
        switch self {
        case .abundant: return Color.abundant
        case .common: return Color.common
        case .fairlyCommon: return Color.fairlyCommon
        case .uncommon: return Color.uncommon
        }
    }
    
    init(relative: Double) {
        switch relative {
        case 0.75...:
            self = .abundant
        case 0.5..<0.75:
            self = .common
        case 0.25..<0.5:
            self = .fairlyCommon
        default:
            self = .uncommon
        }
    }
}

nonisolated struct NearbySpecies: Identifiable, Hashable {
    let species: SpeciesSummary
    let observations: Int
    let relative: Double
    var tier: Tier {
        Tier(relative: relative)
    }
    var id: Int { species.id }
}

extension SpeciesDatabase {
    func fetchCommon(at coordinate: CLLocationCoordinate2D) async -> [NearbySpecies] {
        guard let queue else {
            return []
        }
        
        let cell = cellId(coordinate)
        
        do {
            return try await queue.read {
                db -> [NearbySpecies] in
                
                let rows = try Row.fetchAll(db, sql: """
                    SELECT s.id, s.common_name, s.sci_name, s.domain, i.url, p.d
                    FROM season_packed p
                    JOIN species s ON s.id = p.species_id
                    LEFT JOIN species_image i ON i.species_id = s.id AND i.position = 0
                    WHERE p.cell_id == ?
                """, arguments: [cell])
                
                var totals: [Int: Int] = [:]
                var summaries: [Int: SpeciesSummary] = [:]
                
                for row in rows {
                    let id: Int = row["id"]
                    let data: Data = row["d"]
                    let points = SeasonBlob.decode(data)
                    totals[id, default: 0] += points.reduce(0) { $0 + $1.nObs }

                    
                    if summaries[id] == nil {
                        summaries[id] = SpeciesSummary(
                            id: id,
                            common_name: row["common_name"],
                            sci_name: row["sci_name"],
                            domain: row["domain"],
                            url: row["url"]
                        )
                    }
                }
                
                let byDomain = Dictionary(grouping: summaries.values) { $0.domain }

                let topSpecies: [NearbySpecies] = byDomain.values.flatMap { group -> [NearbySpecies] in
                    let sortedGroup = group.sorted {
                        let a = totals[$0.id, default: 0]
                        let b = totals[$1.id, default: 0]
                        if a != b { return a > b }
                        return $0.common_name < $1.common_name
                    }
                    
                    let maxTotal = max(sortedGroup.first.map { totals[$0.id, default: 0] } ?? 0, 1)
                    
                    return sortedGroup.prefix(15).map {
                        summary in
                        
                        let observations = totals[summary.id, default: 0]
                        let relative = Double(observations) / Double(maxTotal)
                        
                        return NearbySpecies(
                            species: summary,
                            observations: observations,
                            relative: relative
                        )
                    }
                }

                return topSpecies.sorted {
                    if $0.species.domain != $1.species.domain {
                        return $0.species.domain < $1.species.domain
                    }
                    if $0.observations != $1.observations {
                        return $0.observations > $1.observations
                    }
                    return $0.species.common_name < $1.species.common_name
                }
            }
        } catch {
            print("Common fetch error:", error)
            return []
        }
    }
}
