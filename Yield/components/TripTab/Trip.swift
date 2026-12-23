import Foundation
import GRDB

struct Trip:
    Identifiable,
    Codable,
    FetchableRecord,
    MutablePersistableRecord,
    Hashable {
    
    var id: Int64?
    var startedAt: Date
    var endedAt: Date?
    
    enum CodingKeys: String, CodingKey {
        case id
        case startedAt = "started_at"
        case endedAt = "ended_at"
    }
    
    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}

struct TripPoint:
    Identifiable,
    Codable,
    FetchableRecord,
    MutablePersistableRecord {
    
    static let databaseTableName = "trip_point"
    
    var id: Int64?
    var tripId: Int64
    var latitude: Double
    var longitude: Double
    var time: Date
    
    enum CodingKeys: String, CodingKey {
        case id, latitude, longitude, time
        case tripId = "trip_id"
    }
    
    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}

struct TripLog:
    Identifiable,
    Codable,
    FetchableRecord,
    MutablePersistableRecord {
    
    static let databaseTableName = "trip_log"
    
    var id: Int64?
    var tripId: Int64
    var spotId: Int64
    var speciesName: String?
    var amount: Int
    var time: Date
    
    enum CodingKeys: String, CodingKey {
        case id, amount, time
        case tripId = "trip_id"
        case spotId = "spot_id"
        case speciesName = "species_name"
    }
    
    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}
