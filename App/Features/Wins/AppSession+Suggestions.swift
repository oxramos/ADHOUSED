import ADHOUSEDCore
import Foundation
import SwiftData

extension ChoreTask {
    /// Keeps suggestions about this chore away for a month: it was just changed, or it's fine as it is.
    func restFromSuggestions() {
        cadenceSuggestionDismissedUntil = .now.addingTimeInterval(30 * 86_400)
    }

    func restsFromSuggestions(at date: Date) -> Bool {
        cadenceSuggestionDismissedUntil.map { $0 > date } ?? false
    }
}

extension AppSession {
    /// Turns down what the history suggests about a chore.
    func keepAsItIs(_ chore: ChoreTask, in context: ModelContext) {
        let choreID = chore.id
        let before = chore.cadenceSuggestionDismissedUntil
        let isSaved = changeHome(in: context) {
            chore.restFromSuggestions()
            chore.noteEdit()
        }
        guard isSaved else { return }
        HapticsEngine.shared.playMechanicalTap()
        offerUndo("\(chore.title) stays as it is", systemImage: "checkmark.circle.fill") {
            guard let chore = context.activeChore(choreID) else { return }
            self.changeHome(in: context) {
                chore.cadenceSuggestionDismissedUntil = before
                chore.noteEdit()
            }
        }
    }
}
