import ADHOUSEDCore
import Foundation
import SwiftData

extension AppSession {
    /// This iPhone belongs to `person` from now on: their turns, their reminders and their finished chores.
    func usePhone(as person: HouseholdMember, in context: ModelContext, onUndo: @escaping () -> Void = {}) {
        let previous = ADHOUSEDPreferences.shared.activeMemberID
        HapticsEngine.shared.playMechanicalTap()
        guard previous != person.id else { return }
        setPhoneOwner(person.id, in: context)
        offerUndo("\(person.displayName) uses this iPhone now", systemImage: "person.crop.circle.badge.checkmark") {
            self.setPhoneOwner(previous, in: context)
            onUndo()
        }
    }

    /// Adds the person holding this iPhone to a home they joined, when nobody had put them on its list yet.
    /// Returns whether it worked.
    func addMe(
        _ draft: PersonDraft,
        to home: HouseholdSnapshot,
        in context: ModelContext,
        onUndo: @escaping () -> Void
    ) -> Bool {
        guard let householdID = home.householdID else { return false }
        let me = HouseholdMember(
            householdID: householdID,
            displayName: draft.trimmedName,
            emoji: draft.emoji,
            accentHex: PersonDraft.accentHex(besides: home.members.map(\.accentHex)),
            sortOrder: (home.members.map(\.sortOrder).max() ?? -1) + 1,
            updatedAt: .now
        )
        guard changeHome(in: context, { context.insert(me) }) else { return false }

        let id = me.id
        let previous = ADHOUSEDPreferences.shared.activeMemberID
        HapticsEngine.shared.playMechanicalTap()
        setPhoneOwner(id, in: context)
        offerUndo("\(draft.trimmedName) added", systemImage: "person.crop.circle.badge.checkmark") {
            self.attempt {
                try TaskActionService.removePerson(memberID: id, in: context)
                self.setPhoneOwner(previous, in: context)
                onUndo()
            }
        }
        return true
    }

    private func setPhoneOwner(_ id: UUID?, in context: ModelContext) {
        ADHOUSEDPreferences.shared.activeMemberID = id
        // Reminders go to whoever holds the iPhone, so they're scheduled again.
        TaskActionService.awaitableReconcileAndReloadWidgets(in: context)
    }
}
