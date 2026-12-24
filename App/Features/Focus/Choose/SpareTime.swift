import ADHOUSEDCore

/// How long someone has right now.
enum SpareTime: Int, CaseIterable {
    case two = 2
    case five = 5
    case fifteen = 15
    case thirtyOrMore = 30

    /// `nil` when even long chores fit.
    var limit: Int? { self == .thirtyOrMore ? nil : rawValue }

    var title: String { phrase(ChorePhrase.duration(minutes: rawValue)) }
    var spokenTitle: String { phrase(ChorePhrase.spokenDuration(minutes: rawValue)) }

    private func phrase(_ duration: String) -> String {
        self == .thirtyOrMore ? "\(duration) or more" : duration
    }
}
