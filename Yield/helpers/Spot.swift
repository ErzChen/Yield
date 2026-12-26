import Foundation
import CoreLocation
import GRDB

struct Spot:
    Identifiable,
    Codable,
    Hashable,
    FetchableRecord,
    MutablePersistableRecord {
    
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
    var spots: [Spot] = [] { didSet { syncLiveActivity() } }
    var finds: [Find] = []
    var checks: [Checked] = []
    var activeTrip: Trip? = nil { didSet {
        syncLiveActivity()
        syncTripReminders()
    } }
    var tripPoints: [TripPoint] = [] { didSet {
        syncLiveActivity()
        syncTripReminders()
    } }
    var tripLogs: [TripLog] = [] { didSet {
        syncLiveActivity()
        syncTripReminders()
    } }
    var phenology: [Int64: [Int: [Int: Double]]] = [:]
    var isLoaded = false  { didSet { syncLiveActivity() } }
    var shared: UserDatabase { .shared }

    func load() async {
        spots = (try? await shared.fetchSpots()) ?? []
        finds = (try? await shared.fetchFinds()) ?? []
        checks = (try? await shared.fetchChecks()) ?? []
        let trip = try? await shared.fetchActiveTrip()
        if let id = trip?.id {
            tripPoints = (try? await shared.fetchTripPoints(tripId: id)) ?? []
            tripLogs = (try? await shared.fetchTripLogs(tripId: id)) ?? []
        }
        activeTrip = trip
        isLoaded = true
    }
}

// MARK: Today Tab
extension SpotStore {
    func nearby(_ coordinate: CLLocationCoordinate2D, limit: Int = 3) -> [Spot] {
        return nearestSpots(spots, to: coordinate, limit: 3)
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
    
    func spotsByDistance(from coordinate: CLLocationCoordinate2D?) -> [Spot] {
        guard let coordinate else {
            return spots
        }
        return nearestSpots(spots, to: coordinate, limit: spots.count)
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
            let newSpot = try await shared.addSpot(uniqueName(name), coordinate)
            spots.append(newSpot)
            Tutorial.shared.complete(.pin)
            return newSpot
        } catch {
            print("Error creating new spot:", error)
            return nil
        }
    }
    
    @discardableResult func addFinds(
        to spot: Spot,
        domains: String,
        date: Date = Demo.now,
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
            await recordOnTrip(spotId: spotId, date: date, finds: newFinds)
            if newFinds.contains(where: { $0.speciesName == morel }) {
                Tutorial.shared.complete(.log)
            }
            if newFinds.isEmpty {
                Tutorial.shared.complete(.check)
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
            let newName = uniqueName(name, excluding: id)
            try await shared.renameSpot(id, to: newName)
            if let index = spots.firstIndex(where: { $0.id == id }) {
                spots[index].name = newName
            }
            return true
        } catch {
            print("Error renaming spot:", error)
            return false
        }
    }
    
    static let maxNameLength = 40
    
    func uniqueName(_ name: String, excluding id: Int64? = nil) -> String {
        let base = String(name.prefix(Self.maxNameLength))
        let taken = Set(spots.filter { $0.id != id }.map { $0.name.lowercased() })
        var candidate = base
        var number = 2
        while taken.contains(candidate.lowercased()) {
            candidate = "\(base) (\(number))"
            number += 1
        }
        return candidate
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
        guard !Demo.isOn, let spotId = spot.id else {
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
    
    func delete(_ spot: Spot) async -> Bool {
        guard let id = spot.id else {
            return false
        }
        do {
            try await shared.deleteSpot(id)
            spots.removeAll { $0.id == id }
            finds.removeAll { $0.spotId == id }
            checks.removeAll { $0.spotId == id }
            tripLogs.removeAll { $0.spotId == id }
            phenology[id] = nil
            return true
        } catch {
            print("Error deleting spot:", error)
            return false
        }
    }
    
    func deleteDay(_ day: Date, at spot: Spot) async -> Bool {
        guard let id = spot.id else {
            return false
        }
        do {
            try await shared.deleteDay(spotId: id, day: day)
            finds.removeAll { $0.spotId == id && $0.day == day }
            checks.removeAll { $0.spotId == id && $0.day == day }
            await reloadTripLogs()
            return true
        } catch {
            print("Error deleting day:", error)
            return false
        }
    }
    
    private func recordOnTrip(spotId: Int64, date: Date, finds newFinds: [NewFind]) async {
        guard
            let tripId = activeTrip?.id,
            Calendar.current.isDate(date, inSameDayAs: Demo.now)
        else {
            return
        }
        
        var logs = newFinds.map {
            TripLog(id: nil, tripId: tripId, spotId: spotId,
                    speciesName: $0.speciesName, amount: $0.amount, time: .now)
        }
    
        if logs.isEmpty {
            logs = [TripLog(id: nil, tripId: tripId, spotId: spotId,
                            speciesName: nil, amount: 0, time: .now)]
        }
        
        do {
            try await shared.addTripLogs(logs)
            await reloadTripLogs()
        } catch {
            print("Error adding trip log:", error)
        }
    }

    private func reloadTripLogs() async {
        if let id = activeTrip?.id {
            tripLogs = (try? await shared.fetchTripLogs(tripId: id)) ?? []
        }
    }
}

// MARK: Trips
extension SpotStore {
    static let maxTripLength: TimeInterval = 8 * 60 * 60
    static let maxIdle: TimeInterval = 2 * 60 * 60

    func lastActive(_ trip: Trip) -> Date {
        var lastActive = trip.startedAt
        if let last = tripPoints.last {
            let here = CLLocation(latitude: last.latitude, longitude: last.longitude)
            
            if let moved = tripPoints.last(where: {
                here.distance(from: CLLocation(
                    latitude: $0.latitude,
                    longitude: $0.longitude
                )) > 50
            }) {
                lastActive = moved.time
            }
        }
        if let logged = tripLogs.map(\.time).max() {
            lastActive = max(lastActive, logged)
        }
        return lastActive
    }

    func abandonedTripEnd(now: Date = .now) -> Date? {
        guard let trip = activeTrip else {
            return nil
        }
        let lastActive = lastActive(trip)
        let limit = trip.startedAt.addingTimeInterval(Self.maxTripLength)
        if now.timeIntervalSince(lastActive) >= Self.maxIdle {
            return min(lastActive, limit)
        }
        return now >= limit ? limit : nil
    }
    
    @discardableResult func startTrip() async -> Bool {
        if activeTrip != nil {
            return false
        } else {
            do {
                activeTrip = try await shared.startTrip()
                tripPoints = []
                tripLogs = []
                return true
            } catch {
                print("Error start trip:", error)
                return false
            }
        }
    }
    
    @discardableResult func endTrip(at date: Date = .now) async -> Trip? {
        guard var trip = activeTrip, let id = trip.id else {
            return nil
        }
        do {
            try await shared.endTrip(id, at: date)
            trip.endedAt = date
            activeTrip = nil
            tripPoints = []
            tripLogs = []
            Tutorial.shared.complete(.trip)
            return trip
        } catch {
            print("Error ending trip:", error)
            return nil
        }
    }
    
    func addPoint(_ location: CLLocation) async {
        if let id = activeTrip?.id {
            do {
                let point = try await shared.addTripPoint(
                    tripId: id,
                    location: location
                )
                tripPoints.append(point)
                tripPoints.sort { $0.time < $1.time }
            } catch {
                print("Error adding point:", error)
            }
        }
    }
    
    func spotIds(createdFrom start: Date, to end: Date) -> Set<Int64> {
        Set(
            spots
                .filter { $0.createdAt >= start && $0.createdAt <= end }
                .compactMap(\.id)
        )
    }
}
