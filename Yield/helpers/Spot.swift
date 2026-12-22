import Foundation
import CoreLocation
import GRDB

struct Spot: Identifiable, Codable, Hashable, FetchableRecord, MutablePersistableRecord {
    var id: Int64?
    var name: String
    var latitude: Double
    var longitude: Double
    var createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id, name, latitude, longitude
        case createdAt = "created_at"
    }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}

typealias NewFind = (
    speciesId: Int,
    speciesName: String,
    speciesDomain: String,
    amount: Int
)

struct Find: Codable, FetchableRecord, MutablePersistableRecord, Identifiable {
    var id: Int64?
    var spotId: Int64
    var day: Date
    var speciesId: Int
    var speciesName: String
    var speciesDomain: String
    var amount: Int
    
    enum CodingKeys: String, CodingKey {
        case id, day, amount
        case spotId = "spot_id"
        case speciesId = "species_id"
        case speciesName = "species_name"
        case speciesDomain = "species_domain"
    }
    
    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}

struct Checked: Codable, FetchableRecord, MutablePersistableRecord {
    var id: Int64?
    var spotId: Int64
    var day: Date
    var domain: String

    enum CodingKeys: String, CodingKey {
        case id, day, domain
        case spotId = "spot_id"
    }

    mutating func didInsert(_ inserted: InsertionSuccess) { id = inserted.rowID }
}

struct DayEntry: Identifiable {
    let day: Date
    let finds: [Find]
    let checkedDomains: [String]
    var id: Date { day }
}

// MARK: Setup
@Observable final class SpotStore {
    var spots: [Spot] = []
    var finds: [Find] = []
    var checks: [Checked] = []
    var phenology: [Int64: [Int: [Int: Double]]] = [:]
    let shared = UserDatabase.shared

    func load() async {
        spots = (try? await shared.fetchSpots()) ?? []
        finds = (try? await shared.fetchFinds()) ?? []
        checks = (try? await shared.fetchChecks()) ?? []
    }
}

// MARK: Today Tab
extension SpotStore {
    func nearby(_ coordinate: CLLocationCoordinate2D, limit: Int = 5) -> [Spot] {
        return nearestSpots(spots, to: coordinate)
    }
}

// MARK: Map Tab
extension SpotStore {
    static let minimumDistance: CLLocationDistance = 50

    func spot(near coordinate: CLLocationCoordinate2D) -> Spot? {
        guard let closest = nearestSpots(spots, to: coordinate, limit: 1).first else {
            return nil
        }
        let here = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        let there = CLLocation(latitude: closest.latitude, longitude: closest.longitude)
        return here.distance(from: there) < Self.minimumDistance ? closest : nil
    }

    func logFind(_ species: SpeciesSummary, amount: Int, to spot: Spot) async -> Bool {
        await addFinds(
            to: spot,
            domains: species.domain,
            finds: [NewFind(
                speciesId: species.id,
                speciesName: species.common_name,
                speciesDomain: species.domain,
                amount: amount
            )]
        )
    }
    
    func days(for spot: Spot) -> [DayEntry] {
        guard let id = spot.id else {
            return []
        }
        let spotFinds = finds.filter { $0.spotId == id }
        let spotChecks = checks.filter { $0.spotId == id }
        let allDays = Set(spotFinds.map(\.day)).union(spotChecks.map(\.day))

        return allDays.sorted(by: >).map {
            day in
            
            let dayFinds = spotFinds.filter { $0.day == day }
                .sorted { $0.speciesName < $1.speciesName }
            let covered = Set(dayFinds.map(\.speciesDomain))
            let nothing = spotChecks.filter { $0.day == day && !covered.contains($0.domain) }
                .map(\.domain).sorted()
            return DayEntry(day: day, finds: dayFinds, checkedDomains: nothing)
        }
    }
    
    @discardableResult func add(
        _ name: String,
        at coordinate: CLLocationCoordinate2D
    ) async -> Spot? {
        do {
            let newSpot = try await shared.addSpot(name, coordinate)
            spots.append(newSpot)
            return newSpot
        } catch {
            print("Error creating new spot:", error)
            return nil
        }
    }
    
    @discardableResult func addFinds(
        to spot: Spot,
        domains: String,
        date: Date = .now,
        finds newFinds: [NewFind]
    ) async -> Bool {
        guard let spotId = spot.id else {
            return false
        }
        do {
            if newFinds.isEmpty {
                try await shared.addChecks(
                    spotId: spotId, date: date,
                    domains: domains.split(separator: ",").map(String.init)
                )
                checks = try await shared.fetchChecks()
            } else {
                try await shared.addFinds(spotId: spotId, date: date, finds: newFinds)
                finds = try await shared.fetchFinds()
            }
            return true
        } catch {
            print("Error saving:", error)
            return false
        }
    }
    
    func rename(_ spot: Spot, to name: String) async -> Bool {
        guard let id = spot.id else {
            return false
        }
        do {
            try await shared.renameSpot(id, to: name)
            if let index = spots.firstIndex(where: { $0.id == id }) {
                spots[index].name = name
            }
            return true
        } catch {
            print("Error renaming spot:", error)
            return false
        }
    }

    func delete(_ spot: Spot) async -> Bool {
        guard let id = spot.id else {
            return false
        }
        do {
            try await shared.deleteSpot(id)
            spots.removeAll { $0.id == id }
            finds.removeAll { $0.spotId == id }
            checks.removeAll { $0.spotId == id }
            phenology[id] = nil
            return true
        } catch {
            print("Error deleting spot:", error)
            return false
        }
    }
}

// MARK: Spot Page
extension SpotStore {
    func reliabilities(for spot: Spot) -> [SpeciesReliability] {
        guard let id = spot.id else { return [] }
        return speciesReliabilities(
            finds: finds.filter { $0.spotId == id },
            checks: checks.filter { $0.spotId == id },
            phenology: phenology[id] ?? [:]
        )
    }
    
    func loadPhenology(for spot: Spot) async {
        guard let spotId = spot.id else {
            return
        }
        
        var loaded: [Int: [Int: Double]] = [:]
        
        for id in reliabilities(for: spot).map(\.speciesId) {
            let curve = await SpeciesDatabase.shared.seasonCurve(id, spot.coordinate)
            
            if curve.totalObs >= 10 {
                loaded[id] = Dictionary(uniqueKeysWithValues: curve.levels.map {
                    ($0.week, $0.phenology)
                })
            }
        }
        
        phenology[spotId] = loaded
    }
}
