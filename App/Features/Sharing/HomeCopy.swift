import ADHOUSEDCore
import Foundation
import SwiftData
import UniformTypeIdentifiers

/// The home as a file, for people who can't use iCloud.
enum HomeCopy {
    /// Copies end in ".adhoused". Version 1 wrote plain JSON files.
    static let contentTypes = [
        UTType(exportedAs: "com.oxramos.adhoused.household", conformingTo: .json), .json
    ]

    /// Writes a copy to the temporary folder, which iOS clears by itself.
    @MainActor
    static func write(from context: ModelContext) throws -> URL {
        let data = try HouseholdCloudSyncService.shared.exportHouseholdJSON(in: context)
        let day = Date.now.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day())
        let file = URL.temporaryDirectory.appending(path: "ADHOUSED home \(day).adhoused")
        try data.write(to: file, options: .atomic)
        return file
    }
}
