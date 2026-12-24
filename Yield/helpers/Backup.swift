import SwiftUI
import UniformTypeIdentifiers

struct BackupData: Codable {
    static let currentVersion = 1

    var version = BackupData.currentVersion
    var createdAt = Date.now
    let spots: [Spot]
    let finds: [Find]
    let checks: [Checked]
    let trips: [Trip]
    let tripPoints: [TripPoint]
    let tripLogs: [TripLog]
}

nonisolated struct BackupDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.json]

    let data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
