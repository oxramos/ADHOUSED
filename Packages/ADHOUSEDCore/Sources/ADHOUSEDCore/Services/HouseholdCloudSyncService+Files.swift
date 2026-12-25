import Foundation
import SwiftData

/// The home as a file, which works without iCloud.
extension HouseholdCloudSyncService {
    /// Everything about the home, including its history.
    public func exportHouseholdJSON(in context: ModelContext) throws -> Data {
        let household = try TaskActionService.home(in: context) ?? Household(name: "Our home")
        let file = HomeFile(
            exportedAt: .now,
            householdID: household.id,
            householdName: household.name,
            householdUpdatedAt: household.updatedAt,
            awakeStartMinutes: household.awakeStartMinutes,
            awakeEndMinutes: household.awakeEndMinutes,
            members: try TaskActionService.people(in: context).map {
                FiledRecord(id: $0.id, createdAt: $0.createdAt, updatedAt: $0.updatedAt, values: $0.syncRecord.values)
            },
            tasks: try context.fetch(FetchDescriptor<ChoreTask>()).map {
                FiledRecord(id: $0.id, createdAt: $0.createdAt, updatedAt: $0.updatedAt, values: $0.syncRecord.values)
            },
            completions: try context.fetch(FetchDescriptor<CompletionRecord>()).map {
                FiledRecord(id: $0.id, values: CompletionRecord.syncFields.values(of: $0))
            },
            postponements: try context.fetch(FetchDescriptor<DeferralEvent>()).map {
                FiledRecord(id: $0.id, values: DeferralEvent.syncFields.values(of: $0))
            },
            vacationBreaks: preferences.vacationBreaks,
            customCatalogTemplates: preferences.customCatalogTemplates,
            openChoresDigestConfig: preferences.openChoresDigestConfig
        )
        return try file.data()
    }

    /// Adds what's in a file to the home on this iPhone. When something doesn't work, nothing changes.
    public func importHome(from url: URL, in context: ModelContext) throws {
        try add(HomeFile(contentsOf: url), in: context)
    }

    func importHouseholdJSON(_ data: Data, in context: ModelContext) throws {
        try add(HomeFile(data), in: context)
    }

    private func add(_ file: HomeFile, in context: ModelContext) throws {
        try SharedStore.shared.refuseStandIn(context)
        let homeID = try TaskActionService.home(in: context)?.id
        // The others may have deleted chores that this iPhone only knows about from iCloud.
        let sharedRemovals = preferences.homeLink.flatMap { ledgerFile.load(zoneID: $0.zoneID, homeID: homeID) }?.removals
        var contents = try HomeImport(
            file,
            in: context,
            preferences: preferences,
            removals: RemovalLog.current.entries + (sharedRemovals ?? [:]).values,
            now: .now
        )
        try TaskActionService.save(in: context) { try contents.addRows() }
        contents.addSettings()

        let people = try TaskActionService.people(in: context)
        if !people.contains(where: { $0.id == preferences.activeMemberID }) {
            preferences.activeMemberID = people.first?.id
        }
        preferences.hasCompletedOnboarding = true
        TaskActionService.awaitableReconcileAndReloadWidgets(in: context)
    }
}
