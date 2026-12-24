import Foundation

/// One chore to suggest, and why.
struct ChoreSuggestion: Equatable {
    let choreID: UUID
    let reason: String
    /// Said first when it isn't quite what was asked for.
    var note: String?
}
