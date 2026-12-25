import ADHOUSEDCore
import SwiftUI

/// Tells Spotlight and Siri which chores there are and what they're called now.
struct SystemKnowsChores: ViewModifier {
    let chores: [ChoreTask]

    func body(content: Content) -> some View {
        let entities = Set(chores.filter { $0.stillExists && !$0.isArchived }.map(ChoreEntity.init))
        content.task(id: entities) {
            // Several changes in a row are one piece of news.
            guard (try? await Task.sleep(for: .seconds(1))) != nil else { return }
            await ChoreIndexer.update(with: entities)
            AppShortcuts.updateAppShortcutParameters()
        }
    }
}
