import GRDB
import CoreLocation

final class UserDatabase {
    static let shared = UserDatabase()
    private let queue: DatabaseQueue

    private init() {
        let supportDir = try! FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )

        let dbURL = supportDir.appendingPathComponent("user.sqlite")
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
            
            try db.create(table: "checked") { table in
                table.autoIncrementedPrimaryKey("id")
                table.column("spot_id", .integer).notNull().indexed()
                    .references("spot", onDelete: .cascade)
                table.column("day", .datetime).notNull()
                table.column("domain", .text).notNull()
                table.uniqueKey(["spot_id", "day", "domain"])
            }
        }
        try! migrator.migrate(queue)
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
                    .filter(Column("spot_id") == spotId
                            && Column("day") == day
                            && Column("species_id") == item.speciesId)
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
                    .filter(Column("spot_id") == spotId
                            && Column("day") == day
                            && Column("domain") == domain)
                    .fetchCount(db) > 0
                if !exists {
                    var check = Checked(id: nil, spotId: spotId, day: day, domain: domain)
                    try check.insert(db)
                }
            }
        }
    }
}
