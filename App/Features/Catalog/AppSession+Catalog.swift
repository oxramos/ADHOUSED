import ADHOUSEDCore
import SwiftData
import SwiftUI

extension AppSession {
    /// Adds chores from the catalog to the home and offers to take them out again. Returns whether it worked.
    func addChores(
        _ templates: [StarterChoreTemplate],
        lastDone seed: InitialFreshnessSeed,
        assignment: AssignmentMode,
        in context: ModelContext
    ) -> Bool {
        let batch = StarterCatalogSeeder.startingOrder(of: templates)
            .map { (template: $0, seed: seed, assignment: assignment) }
        var added: [ChoreTask] = []
        attempt {
            do {
                let chores = try TaskActionService.adoptCatalogTemplates(batch, in: context)
                // "Just done" is a real date. The other two are only there to spread chores out.
                if seed != .fresh { chores.forEach { $0.startNotDoneYet() } }
                try context.save()
                added = chores
            } catch {
                context.rollback()
                throw error
            }
        }
        guard let first = added.first else { return false }

        let ids = added.map(\.id)
        let subject = added.count == 1 ? first.title : ChorePhrase.chores(added.count)
        HapticsEngine.shared.playMechanicalTap()
        offerUndo("\(subject) added", systemImage: "plus.circle.fill") {
            self.attempt { try TaskActionService.deleteChores(taskIDs: ids, in: context) }
        }
        return true
    }

    /// Puts an archived chore back on the list, with its history.
    func bringBack(_ chore: ChoreTask, in context: ModelContext) {
        let id = chore.id
        attempt {
            try TaskActionService.setArchived(false, taskID: id, in: context)
            offerUndo("\(chore.title) is back", systemImage: "arrow.uturn.backward.circle.fill") {
                self.attempt { try TaskActionService.setArchived(true, taskID: id, in: context) }
            }
        }
    }

    // MARK: - The person's own templates

    /// Keeps a chore in the catalog under "Yours", ready to be added again.
    func saveTemplate(_ template: StarterChoreTemplate, in context: ModelContext) {
        let previous = preferences.customCatalogTemplates.first { $0.id == template.id }
        guard changeTemplates(in: context, { $0.addOrUpdateCustomCatalogTemplate(template) }) else { return }
        let message = previous == nil ? "\(template.title) saved to Yours" : "\(template.title) changed"
        offerUndo(message, systemImage: "bookmark.fill") {
            self.changeTemplates(in: context) { preferences in
                if let previous {
                    preferences.addOrUpdateCustomCatalogTemplate(previous)
                } else {
                    preferences.removeCustomCatalogTemplate(id: template.id)
                }
            }
        }
    }

    func removeTemplate(_ template: StarterChoreTemplate, in context: ModelContext) {
        let templates = preferences.customCatalogTemplates
        guard let position = templates.firstIndex(where: { $0.id == template.id }) else { return }
        guard changeTemplates(in: context, { $0.removeCustomCatalogTemplate(id: template.id) }) else { return }
        offerUndo("\(template.title) removed from Yours", systemImage: "bookmark.slash.fill") {
            self.changeTemplates(in: context) { preferences in
                let end = preferences.customCatalogTemplates.count
                preferences.customCatalogTemplates.insert(template, at: min(position, end))
            }
        }
    }

    private var preferences: ADHOUSEDPreferences { .shared }

    /// A shared home shares its templates too, so changing them counts as an edit of the home. Returns whether it
    /// worked.
    @discardableResult
    private func changeTemplates(in context: ModelContext, _ change: (ADHOUSEDPreferences) -> Void) -> Bool {
        let isNoted = changeHome(in: context) {
            let oldestFirst = FetchDescriptor<Household>(sortBy: [SortDescriptor(\.createdAt)])
            try context.fetch(oldestFirst).first?.noteEdit()
        }
        if isNoted { withAnimation(.snappy) { change(preferences) } }
        return isNoted
    }
}
