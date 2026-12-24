import ADHOUSEDCore
import Foundation
import SwiftData

extension AppSession {
    /// Saves a change to the home or anything in it and passes it on to reminders, widgets and shared iPhones.
    /// If it can't be saved, it's taken back. Returns whether it worked.
    @discardableResult
    func changeHome(in context: ModelContext, _ change: () throws -> Void) -> Bool {
        var isSaved = false
        attempt {
            do {
                try change()
                try context.save()
            } catch {
                context.rollback()
                throw error
            }
            isSaved = true
            TaskActionService.awaitableReconcileAndReloadWidgets(in: context)
        }
        return isSaved
    }

    /// Edits the home itself: its name, its hours, or one of the settings everyone in a shared home has in common.
    func changeHome(_ household: Household, in context: ModelContext, _ change: (Household) -> Void) {
        changeHome(in: context) {
            change(household)
            household.noteEdit()
        }
    }

    /// Edits someone in the home. Looks them up first, because they may have been removed on another iPhone while their
    /// page was open here.
    func changePerson(_ id: UUID, in context: ModelContext, _ change: (HouseholdMember) -> Void) {
        changeHome(in: context) {
            let match = FetchDescriptor<HouseholdMember>(predicate: #Predicate { $0.id == id })
            guard let person = try context.fetch(match).first else { return }
            change(person)
            // Only ever forward: the later edit wins, and the clock of another iPhone may be ahead.
            person.updatedAt = max(.now, (person.updatedAt ?? .distantPast).addingTimeInterval(1))
        }
    }

    /// Adds someone to the home. Returns whether it worked.
    func addPerson(_ draft: PersonDraft, to home: HouseholdSnapshot, in context: ModelContext) -> Bool {
        guard let householdID = home.householdID else { return false }
        let person = HouseholdMember(
            householdID: householdID,
            displayName: draft.trimmedName,
            emoji: draft.emoji,
            accentHex: PersonDraft.accentHex(besides: home.members.map(\.accentHex)),
            sortOrder: (home.members.map(\.sortOrder).max() ?? -1) + 1,
            updatedAt: .now
        )
        guard changeHome(in: context, { context.insert(person) }) else { return false }

        let id = person.id
        HapticsEngine.shared.playMechanicalTap()
        offerUndo("\(draft.trimmedName) added", systemImage: "person.crop.circle.badge.checkmark") {
            self.attempt { try TaskActionService.removePerson(memberID: id, in: context) }
        }
        return true
    }

    /// Erases the home and goes back to setup. Call it once Settings is closed.
    func startOver(in context: ModelContext) {
        // Undoing something from before would bring back a piece of the old home.
        dismissUndo()
        attempt {
            try TaskActionService.startOver(in: context)
            selectedTab = .today
            homePath = []
            filter = ChoreFilter()
            passedOver = []
        }
    }
}
