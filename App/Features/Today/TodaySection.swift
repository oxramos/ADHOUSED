import Foundation

/// The parts of Today that can show more. Which ones do is remembered as long as the app is open.
enum TodaySection: Hashable {
    /// Someone else's chores. `nil` stands for nobody who still lives here.
    case person(UUID?)
    case saved
    case whenever
    case done
}
