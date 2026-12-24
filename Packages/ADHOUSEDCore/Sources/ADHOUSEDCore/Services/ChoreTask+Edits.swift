import Foundation

public extension ChoreTask {
    /// Notes that someone changed the chore. The time only ever moves forward, because the later edit wins when two
    /// iPhones disagree, and the clock of the other iPhone may be ahead.
    func noteEdit(at now: Date = .now) {
        updatedAt = updatedAt.next(at: now)
    }
}

public extension Household {
    /// Notes that someone changed the home. Like a chore's, the time only ever moves forward.
    func noteEdit(at now: Date = .now) {
        updatedAt = updatedAt.next(at: now)
    }
}

extension ChoreTask {
    /// The length of the chore's interval. A month counts as 30 days.
    var intervalDays: Int {
        max(1, Int(intervalUnit.approximateDays(count: intervalCount)))
    }

    /// Puts the chore back on the list if it was postponed or paused.
    func clearPostponement() {
        deferredUntilDate = nil
        pausedUntil = nil
        deferralCount = 0
    }

    func release() {
        claimedByMemberID = nil
        claimedExpiresAt = nil
    }
}

private extension Date {
    func next(at now: Date) -> Date {
        now > self ? now : addingTimeInterval(1)
    }
}
