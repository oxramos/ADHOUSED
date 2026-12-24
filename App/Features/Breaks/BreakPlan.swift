import ADHOUSEDCore
import Foundation

/// A new or changed break, and the breaks it takes the place of.
///
/// While someone is away their chores wait, and the length of the break is added back afterwards. Two breaks that
/// overlap would add the same days twice, so they become one, from the earlier start to the later end.
struct BreakPlan {
    let window: VacationBreakWindow
    /// The version being changed, if any, and every break joined into `window`.
    let replaced: [VacationBreakWindow]

    init(_ proposed: VacationBreakWindow, among existing: [VacationBreakWindow]) {
        var joined = proposed
        var replaced = existing.filter { $0.id == proposed.id }
        var others = existing.filter { $0.id != proposed.id }
        // Growing to cover one break can make it reach the next, so look again after each.
        while let index = others.firstIndex(where: { $0.startDate < joined.endDate && $0.endDate > joined.startDate }) {
            let other = others.remove(at: index)
            joined.startDate = min(joined.startDate, other.startDate)
            joined.endDate = max(joined.endDate, other.endDate)
            replaced.append(other)
        }
        window = joined
        self.replaced = replaced
    }
}
