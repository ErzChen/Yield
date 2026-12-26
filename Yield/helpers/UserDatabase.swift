import GRDB
import CoreLocation

final class UserDatabase {
    static private(set) var shared = UserDatabase(file: "user.sqlite")
    private let queue: DatabaseQueue

    private init(file: String) {
        let supportDir = try! FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )

        let dbURL = supportDir.appendingPathComponent(file)
        queue = try! DatabaseQueue(path: dbURL.path)

        var migrator = DatabaseMigrator()
        #if DEBUG
        migrator.eraseDatabaseOnSchemaChange = true
        #endif
        migrator.registerMigration("v1") {
            db in

            try db.create(table: "spot") {
                table in

                table.autoIncrementedPrimaryKey("id")
                table.column("name", .text).notNull()
                table.column("latitude", .double).notNull()
                table.column("longitude", .double).notNull()
                table.column("created_at", .datetime).notNull()
            }
            
            try db.create(table: "find") {
                table in
                
                table.autoIncrementedPrimaryKey("id")
                table.column("spot_id", .integer).notNull().indexed()
                    .references("spot", onDelete: .cascade)
                table.column("day", .datetime).notNull()
                table.column("species_id", .integer).notNull()
                table.column("species_name", .text).notNull()
                table.column("species_domain", .text).notNull()
                table.column("amount", .integer).notNull()
                table.uniqueKey(["spot_id", "day", "species_id"])
            }
            
            try db.create(table: "checked") {
                table in
                
                table.autoIncrementedPrimaryKey("id")
                table.column("spot_id", .integer).notNull().indexed()
                    .references("spot", onDelete: .cascade)
                table.column("day", .datetime).notNull()
                table.column("domain", .text).notNull()
                table.uniqueKey(["spot_id", "day", "domain"])
            }
            
            try db.create(table: "trip") {
                table in
                
                table.autoIncrementedPrimaryKey("id")
                table.column("started_at", .datetime).notNull()
                table.column("ended_at")
            }
            
            try db.create(table: "trip_point") {
                table in
                
                table.autoIncrementedPrimaryKey("id")
                table.column("trip_id", .integer).notNull().indexed()
                    .references("trip", onDelete: .cascade)
                table.column("latitude", .double).notNull()
                table.column("longitude", .double).notNull()
                table.column("time", .datetime).notNull()
            }
            
            try db.create(table: "trip_log") {
                table in
                
                table.autoIncrementedPrimaryKey("id")
                table.column("trip_id", .integer).notNull().indexed()
                    .references("trip", onDelete: .cascade)
                table.column("spot_id", .integer).notNull().indexed()
                    .references("spot", onDelete: .cascade)
                table.column("species_name", .text)
                table.column("amount", .integer).notNull()
                table.column("time", .datetime).notNull()
            }
        }
        try! migrator.migrate(queue)
    }
    
    static func useDemoDatabase() {
        if let dir = try? FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask,
            appropriateFor: nil, create: true
        ) {
            try? FileManager.default.removeItem(at: dir.appendingPathComponent("demo.sqlite"))
        }
        shared = UserDatabase(file: "demo.sqlite")
    }
    
    static func deleteDemoDatabase() {
        if let dir = try? FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask,
            appropriateFor: nil, create: true
        ) {
            try? FileManager.default.removeItem(
                at: dir.appendingPathComponent("demo.sqlite")
            )
        }
    }

    func deleteTrip(_ id: Int64) async throws {
        try await queue.write {
            db in
            
            _ = try Trip.deleteOne(db, key: id)
        }
    }

    func deleteTrips(olderThan days: Int) async throws {
        let cutoff = Date.now.addingTimeInterval(-Double(days) * 86_400)
        try await queue.write {
            db in
            
            _ = try Trip.filter(
                Column("ended_at") != nil
                && Column("ended_at"
            ) < cutoff).deleteAll(db)
        }
    }

    static func useRealDatabase() {
        shared = UserDatabase(file: "user.sqlite")
    }
}

// MARK: Spots
extension UserDatabase {
    func fetchSpots() async throws -> [Spot] {
        return try await queue.read {
            db in

            try Spot.fetchAll(db)
        }
    }

    func addSpot(
        _ name: String,
        _ coordinate: CLLocationCoordinate2D
    ) async throws -> Spot {
        try await queue.write {
            db in

            var spot = Spot(
                id: nil,
                name: name,
                latitude: coordinate.latitude,
                longitude: coordinate.longitude,
                createdAt: .now
            )
            try spot.insert(db)
            return spot
        }
    }
    
    func renameSpot(_ id: Int64, to name: String) async throws {
        try await queue.write {
            db in
            
            _ = try Spot.filter(Column("id") == id)
                .updateAll(db, Column("name").set(to: name))
        }
    }

    func deleteSpot(_ id: Int64) async throws {
        try await queue.write {
            db in
            
            _ = try Spot.deleteOne(db, key: id)
        }
    }
}

// MARK: Finds and checks
extension UserDatabase {
    func fetchFinds() async throws -> [Find] {
        try await queue.read { db in try Find.fetchAll(db) }
    }

    func fetchChecks() async throws -> [Checked] {
        try await queue.read { db in try Checked.fetchAll(db) }
    }

    func addFinds(spotId: Int64, date: Date, finds: [NewFind]) async throws {
        let day = Calendar.current.startOfDay(for: date)
        try await queue.write {
            db in
            
            for item in finds {
                if var existing = try Find
                    .filter(
                        Column("spot_id") == spotId
                        && Column("day") == day
                        && Column("species_id") == item.speciesId
                    )
                    .fetchOne(db) {
                    existing.amount += item.amount
                    try existing.update(db)
                } else {
                    var find = Find(
                        id: nil, spotId: spotId, day: day,
                        speciesId: item.speciesId, speciesName: item.speciesName,
                        speciesDomain: item.speciesDomain, amount: item.amount
                    )
                    try find.insert(db)
                }
            }
        }
    }

    func addChecks(spotId: Int64, date: Date, domains: [String]) async throws {
        let day = Calendar.current.startOfDay(for: date)
        try await queue.write {
            db in
            
            for domain in domains {
                let exists = try Checked
                    .filter(
                        Column("spot_id") == spotId
                        && Column("day") == day
                        && Column("domain") == domain
                    )
                    .fetchCount(db) > 0
                if !exists {
                    var check = Checked(id: nil, spotId: spotId, day: day, domain: domain)
                    try check.insert(db)
                }
            }
        }
    }
    
    func deleteDay(spotId: Int64, day: Date) async throws {
        guard let nextDay = Calendar.current.date(byAdding: .day, value: 1, to: day) else {
            return
        }
        try await queue.write {
            db in

            _ = try Find
                .filter(Column("spot_id") == spotId && Column("day") == day)
                .deleteAll(db)
            _ = try Checked
                .filter(Column("spot_id") == spotId && Column("day") == day)
                .deleteAll(db)
            _ = try TripLog
                .filter(Column("spot_id") == spotId
                        && Column("time") >= day
                        && Column("time") < nextDay)
                .deleteAll(db)
        }
    }
}

// MARK: Trips
extension UserDatabase {
    func startTrip() async throws -> Trip {
        try await queue.write {
            db in

            var trip = Trip(
                id: nil,
                startedAt: .now,
                endedAt: nil
            )
            try trip.insert(db)
            return trip
        }
    }
    
    func endTrip(_ id: Int64, at date: Date) async throws {
        try await queue.write {
            db in

            _ = try Trip.filter(Column("id") == id)
                .updateAll(db, Column("ended_at").set(to: date))
        }
    }
    
    func fetchActiveTrip() async throws -> Trip? {
        try await queue.read {
            db in
            
            try Trip.filter(Column("ended_at") == nil)
                .fetchOne(db)
        }
    }
    
    func addTripPoint(
        tripId: Int64,
        location: CLLocation
    ) async throws -> TripPoint {
        try await queue.write {
            db in
            
            var tripPoint = TripPoint(
                id: nil,
                tripId: tripId,
                latitude: location.coordinate.latitude,
                longitude: location.coordinate.longitude,
                time: location.timestamp
            )
            try tripPoint.insert(db)
            return tripPoint
        }
    }
    
    func fetchTripPoints(tripId: Int64) async throws -> [TripPoint] {
        try await queue.read {
            db in
            
            try TripPoint.filter(Column("trip_id") == tripId)
                .order(Column("time"))
                .fetchAll(db)
        }
    }
    
    func addTripLogs(_ logs: [TripLog]) async throws {
        try await queue.write {
            db in
            
            for var log in logs {
                try log.insert(db)
            }
        }
    }
    
    func fetchTripLogs(tripId: Int64) async throws -> [TripLog] {
        try await queue.read {
            db in
            
            
            try TripLog.filter(Column("trip_id") == tripId)
                .fetchAll(db)
        }
    }
    
    func fetchPastTrips() async throws -> [Trip] {
        try await queue.read {
            db in

            try Trip.filter(Column("ended_at") != nil)
                .order(Column("started_at").desc)
                .fetchAll(db)
        }
    }
}

// MARK: Backup
extension UserDatabase {
    func makeBackup() async throws -> BackupData {
        try await queue.read {
            db in
            
            let trips = try Trip.filter(Column("ended_at") != nil).fetchAll(db)
            let tripIds = Set(trips.compactMap(\.id))

            return BackupData(
                spots: try Spot.fetchAll(db),
                finds: try Find.fetchAll(db),
                checks: try Checked.fetchAll(db),
                trips: trips,
                tripPoints: try TripPoint.fetchAll(db).filter { tripIds.contains($0.tripId) },
                tripLogs: try TripLog.fetchAll(db).filter { tripIds.contains($0.tripId) }
            )
        }
    }
    
    func restore(_ backup: BackupData) async throws {
        try await queue.write {
            db in
            
            _ = try Spot.deleteAll(db)
            _ = try Trip.deleteAll(db)

            for var spot in backup.spots { try spot.insert(db) }
            for var trip in backup.trips { try trip.insert(db) }
            for var find in backup.finds { try find.insert(db) }
            for var check in backup.checks { try check.insert(db) }
            for var point in backup.tripPoints { try point.insert(db) }
            for var log in backup.tripLogs { try log.insert(db) }
        }
    }
}
