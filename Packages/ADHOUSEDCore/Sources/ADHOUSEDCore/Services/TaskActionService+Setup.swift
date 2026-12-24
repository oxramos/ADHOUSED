import Foundation
import SwiftData

/// Setting up a home, adding chores from the catalog, and starting over.
public extension TaskActionService {
    /// Creates the home, its people and their first chores. What's there already stays.
    /// - Parameter daytime: When reminders may arrive, in minutes after midnight.
    @discardableResult
    static func bootstrapHousehold(
        householdName: String,
        memberSpecs: [(name: String, emoji: String, hex: String)],
        selectedTemplates: [(template: StarterChoreTemplate, seed: InitialFreshnessSeed, assignment: AssignmentMode)],
        daytime: (start: Int, end: Int)? = nil,
        in context: ModelContext,
        preferences: ADHOUSEDPreferences = .shared,
        now: Date = .now
    ) throws -> Household {
        let household = try home(in: context) ?? Household(createdAt: now, updatedAt: now)
        let name = householdName.trimmingCharacters(in: .whitespacesAndNewlines)
        var members = try people(in: context)

        try save(in: context) {
            if household.modelContext == nil { context.insert(household) }
            household.name = name.isEmpty ? "Our home" : name
            if let daytime { (household.awakeStartMinutes, household.awakeEndMinutes) = daytime }
            household.noteEdit(at: now)
            if members.isEmpty {
                let specs = memberSpecs.isEmpty ? [("Me", "🦊", "#4E9F6E")] : memberSpecs
                members = specs.enumerated().map { position, spec in
                    HouseholdMember(
                        householdID: household.id,
                        displayName: spec.name,
                        emoji: spec.emoji,
                        accentHex: spec.hex,
                        sortOrder: position,
                        createdAt: now,
                        updatedAt: now
                    )
                }
                members.forEach(context.insert)
            }
            makeChores(from: selectedTemplates, for: members, in: household, now: now).forEach(context.insert)
        }

        if !members.contains(where: { $0.id == preferences.activeMemberID }) {
            preferences.activeMemberID = members.first?.id
        }
        preferences.hasCompletedOnboarding = true
        awaitableReconcileAndReloadWidgets(in: context, now: now)
        return household
    }

    /// Adds chores from the catalog to the home.
    @discardableResult
    static func adoptCatalogTemplates(
        _ selectedTemplates: [(template: StarterChoreTemplate, seed: InitialFreshnessSeed, assignment: AssignmentMode)],
        in context: ModelContext,
        now: Date = .now
    ) throws -> [ChoreTask] {
        guard !selectedTemplates.isEmpty else { return [] }
        let household = try home(in: context) ?? Household(name: "Our home", createdAt: now, updatedAt: now)
        let chores = makeChores(from: selectedTemplates, for: try people(in: context), in: household, now: now)
        try save(in: context) {
            if household.modelContext == nil { context.insert(household) }
            chores.forEach(context.insert)
        }
        awaitableReconcileAndReloadWidgets(in: context, now: now)
        return chores
    }

    /// Clears the home from this iPhone, so setup can begin again. How the app looks and feels stays.
    ///
    /// Nothing is deleted for anyone else. If someone else shared this home, it goes on without this iPhone. If it was
    /// shared from here, the others keep everything they have, but their iPhones aren't in step with each other anymore.
    static func startOver(
        in context: ModelContext,
        preferences: ADHOUSEDPreferences = .shared,
        now: Date = .now
    ) throws {
        try save(in: context) {
            try context.fetch(FetchDescriptor<CompletionRecord>()).forEach(context.delete)
            try context.fetch(FetchDescriptor<DeferralEvent>()).forEach(context.delete)
            try context.fetch(FetchDescriptor<ChoreTask>()).forEach(context.delete)
            try context.fetch(FetchDescriptor<HouseholdMember>()).forEach(context.delete)
            try context.fetch(FetchDescriptor<Household>()).forEach(context.delete)
        }
        // From here on this iPhone has nothing to do with a shared home, so an empty home never reaches the others.
        HouseholdCloudSyncService.shared.forgetSharedHome()
        RemovalLog.current.clear()

        preferences.hasCompletedOnboarding = false
        preferences.activeMemberID = nil
        preferences.vacationBreaks = []
        preferences.customCatalogTemplates = []
        preferences.openChoresDigestConfig = OpenChoresDigestConfig()
        preferences.dailyCapacity = nil
        preferences.freshStartDismissedUntil = nil
        preferences.pendingSprintLaunchTaskID = nil
        FocusTimerController.shared.cancel()
        awaitableReconcileAndReloadWidgets(in: context, now: now)
    }

    private static func makeChores(
        from selected: [(template: StarterChoreTemplate, seed: InitialFreshnessSeed, assignment: AssignmentMode)],
        for people: [HouseholdMember],
        in household: Household,
        now: Date
    ) -> [ChoreTask] {
        let peopleIDs = people.map(\.id)
        return selected.enumerated().map { index, item in
            let template = item.template
            let startsFrom = StarterCatalogSeeder.initialLastCompletedDate(
                for: template,
                seed: item.seed,
                indexInBatch: index,
                totalBatchCount: selected.count,
                now: now
            )
            // Taking turns or choosing someone needs at least two people.
            let assignment = peopleIDs.count > 1 ? item.assignment : .anyone
            let assignedIDs = switch assignment {
            case .anyone: [UUID]()
            case .assigned: [peopleIDs[index % peopleIDs.count]]
            case .alternating: peopleIDs
            }
            return ChoreTask(
                householdID: household.id,
                title: template.title,
                iconSymbol: template.iconSymbol,
                room: template.room,
                scheduleMode: template.scheduleMode,
                intervalUnit: template.intervalUnit,
                intervalCount: template.intervalCount,
                fixedRuleKind: .weeklyDays,
                fixedWeekdays: template.fixedWeekdays,
                // Only "just done" is a real date. The others spread chores out, and nobody did them on that day.
                lastCompletedAt: item.seed == .fresh ? startsFrom : nil,
                energyLevel: template.energyLevel,
                estimatedMinutes: template.estimatedMinutes,
                remindersEnabled: true,
                nagIntervalMinutes: template.suggestedNagMinutes,
                intensityTier: template.suggestedTier,
                assignmentMode: assignment,
                assignedMemberIDs: assignedIDs,
                currentTurnIndex: assignedIDs.isEmpty ? 0 : index % assignedIDs.count,
                firstStep: template.firstStep,
                freshnessAnchorDate: item.seed == .fresh ? nil : startsFrom,
                createdAt: now
            )
        }
    }
}
