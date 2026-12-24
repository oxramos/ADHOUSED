import ADHOUSEDCore
import Foundation
import SwiftData

/// Everything someone answered so far. The home is made from it in one go at the end, and until then it's kept, so
/// closing the app halfway doesn't mean starting over.
struct OnboardingDraft: Codable, Equatable {
    /// The steps after the first one that are open.
    var path: [OnboardingStep] = []
    var me = PersonDraft()
    var others: [PersonDraft] = []
    var assignment = AssignmentMode.anyone
    var rooms: Set<RoomCategory> = [.kitchen, .bathroom, .bedroom, .living, .laundry, .entryAndTrash]
    var selection = CatalogSelection()
    /// When reminders may arrive, in minutes after midnight.
    var dayStart = 8 * 60 + 30
    var dayEnd = 21 * 60 + 30

    init() {
        for room in rooms { selection.pick(room.recommendedChores) }
    }

    /// The person holding this iPhone and everyone they named.
    private var people: [PersonDraft] {
        [me] + others.filter { !$0.trimmedName.isEmpty }
    }

    // MARK: Keeping it

    private static let key = "onboarding.draft"

    static func restored() -> OnboardingDraft {
        UserDefaults.standard.data(forKey: key)
            .flatMap { try? JSONDecoder().decode(OnboardingDraft.self, from: $0) } ?? OnboardingDraft()
    }

    func keep() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults.standard.set(data, forKey: Self.key)
    }

    static func forget() {
        UserDefaults.standard.removeObject(forKey: key)
    }

    // MARK: The home

    /// Makes the home with its people and first chores. Afterwards the app shows Today.
    @MainActor
    func makeHome(in context: ModelContext) throws {
        let chores = StarterCatalogSeeder.startingOrder(of: selection.chosen(from: StarterCatalog.allTemplates))
        let specs = people.reduce(into: [(name: String, emoji: String, hex: String)]()) { specs, person in
            let name = person.trimmedName.isEmpty ? "Me" : person.trimmedName
            specs.append((name, person.emoji, PersonDraft.accentHex(besides: specs.map(\.hex))))
        }
        let home = try TaskActionService.bootstrapHousehold(
            householdName: "",
            memberSpecs: specs,
            selectedTemplates: chores.map { (template: $0, seed: .autoStagger, assignment: assignment) },
            in: context
        )
        Self.forget()
        do {
            home.awakeStartMinutes = dayStart
            home.awakeEndMinutes = dayEnd
            try context.fetch(FetchDescriptor<ChoreTask>()).forEach { $0.startNotDoneYet() }
            try context.save()
        } catch {
            // The home itself is saved already. It just keeps the usual hours.
            context.rollback()
            throw error
        }
    }
}

extension RoomCategory {
    /// Chores from the catalog that suit almost every home with this room.
    var recommendedChores: [StarterChoreTemplate] {
        StarterCatalog.allTemplates.filter { $0.room == self && $0.recommendedByDefault }
    }
}
