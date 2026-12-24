import ADHOUSEDCore

/// Chores picked from the catalog but not added yet. Onboarding keeps one in its saved draft.
struct CatalogSelection: Codable, Equatable {
    private var picked: Set<String> = []
    /// Days chosen for chores that come round on set days, by template.
    private var weekdays: [String: [Int]] = [:]

    func contains(_ template: StarterChoreTemplate) -> Bool {
        picked.contains(template.id)
    }

    mutating func toggle(_ template: StarterChoreTemplate) {
        if picked.remove(template.id) == nil { picked.insert(template.id) }
    }

    mutating func pick(_ templates: [StarterChoreTemplate]) {
        picked.formUnion(templates.map(\.id))
    }

    mutating func drop(_ templates: [StarterChoreTemplate]) {
        picked.subtract(templates.map(\.id))
    }

    /// The days a chore on set days comes round: the ones chosen here, or the catalog's example.
    subscript(weekdaysFor template: StarterChoreTemplate) -> [Int] {
        get { weekdays[template.id] ?? template.fixedWeekdays }
        set { weekdays[template.id] = newValue }
    }

    /// The picked ones among these, with the chosen days filled in.
    func chosen(from templates: [StarterChoreTemplate]) -> [StarterChoreTemplate] {
        templates.filter(contains).map { template in
            var chosen = template
            chosen.fixedWeekdays = self[weekdaysFor: template]
            return chosen
        }
    }
}
