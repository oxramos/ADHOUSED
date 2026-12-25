import Foundation

/// A home as a file, to keep as a copy or to send to someone who can't use iCloud.
///
/// Version 1 can open these files, and this version opens the ones from version 1. That's why the names say tasks and
/// household, and why everything that version 1 didn't write can be missing.
struct HomeFile: Codable {
    var exportedAt: Date
    var householdID: UUID
    var householdName: String
    var householdUpdatedAt: Date?
    var awakeStartMinutes: Int
    var awakeEndMinutes: Int
    var members: [FiledRecord<HouseholdMember>]
    var tasks: [FiledRecord<ChoreTask>]
    var completions: [FiledRecord<CompletionRecord>]?
    var postponements: [FiledRecord<DeferralEvent>]?
    var vacationBreaks: [VacationBreakWindow]?
    var customCatalogTemplates: [StarterChoreTemplate]?
    var openChoresDigestConfig: OpenChoresDigestConfig?
}

extension HomeFile {
    /// Reads all of it or throws, so a damaged file never gets halfway into someone's home.
    init(_ data: Data) throws(HomeFileError) {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            self = try decoder.decode(HomeFile.self, from: data)
        } catch {
            throw .unreadable
        }
    }

    /// Reads a file that iOS gave the app access to, for example from Files or a message.
    init(contentsOf url: URL) throws(HomeFileError) {
        let hasAccess = url.startAccessingSecurityScopedResource()
        defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { throw .unreadable }
        try self.init(data)
    }

    func data() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(self)
    }
}

enum HomeFileError: LocalizedError {
    case unreadable

    var errorDescription: String? {
        "The file is damaged, or it isn't a copy of an ADHOUSED home. Your chores are unchanged."
    }
}
