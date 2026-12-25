import ADHOUSEDCore

/// Which chores from the catalog this home already has. They're compared by name, because a chore keeps no link to the
/// template it came from and may just as well have been typed in.
struct CatalogStandings {
    enum Standing {
        case available
        case added
        case archived(ChoreTask)
    }

    private let active: Set<String>
    private let archived: [String: ChoreTask]

    init(home: HouseholdSnapshot) {
        // Someone else in the home may have deleted a chore a moment ago.
        let chores = home.chores.map(\.chore).filter(\.stillExists)
        active = Set(chores.map { QuickAddParser.nameKey($0.title) })
        archived = Dictionary(
            home.archivedChores.filter(\.stillExists).map { (QuickAddParser.nameKey($0.title), $0) },
            uniquingKeysWith: { first, _ in first }
        )
    }

    func standing(of template: StarterChoreTemplate) -> Standing {
        let names = Self.builtInNames[template.id] ?? Self.names(of: template)
        if names.contains(where: active.contains) { return .added }
        return names.lazy.compactMap { archived[$0] }.first.map(Standing.archived) ?? .available
    }

    func isAvailable(_ template: StarterChoreTemplate) -> Bool {
        if case .available = standing(of: template) { true } else { false }
    }

    /// Worked out once, since every row asks for them again with each letter typed into the search field.
    private static let builtInNames = Dictionary(
        uniqueKeysWithValues: StarterCatalog.allTemplates.map { ($0.id, names(of: $0)) }
    )

    private static func names(of template: StarterChoreTemplate) -> [String] {
        StarterCatalog.knownTitles(of: template).map(QuickAddParser.nameKey)
    }
}
