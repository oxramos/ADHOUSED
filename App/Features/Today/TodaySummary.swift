import ADHOUSEDCore

/// Today in a few words, for the header, the navigation bar and VoiceOver.
struct TodaySummary: Equatable {
    let left: Int
    let minutesLeft: Int
    let done: Int

    init(home: HouseholdSnapshot, plan: TodayPlan) {
        left = home.remaining.count
        minutesLeft = home.remainingMinutes
        // A chore counts from the tap on, while it still shows its check mark.
        done = plan.done.count + home.dueToday.count(where: \.isSettling)
    }

    /// Share of today's chores that are done, 0...1. A day without any counts as done.
    var progress: Double {
        left + done == 0 ? 1 : Double(done) / Double(left + done)
    }

    var title: String {
        if left > 0 { return "\(left) left" }
        return done > 0 ? "All done" : "Nothing due"
    }

    var detail: String? {
        if left > 0 { return "About \(ChorePhrase.roughDuration(minutes: minutesLeft))" }
        return done > 0 ? "\(done) done today" : nil
    }

    /// "3 chores left, about 14 minutes, 2 of 5 done".
    var spoken: String {
        guard left > 0 else {
            return done > 0 ? "All done, \(ChorePhrase.chores(done)) done today" : "Nothing due today"
        }
        let size = "\(ChorePhrase.chores(left)) left, about \(ChorePhrase.roughDuration(minutes: minutesLeft))"
        return done > 0 ? "\(size), \(done) of \(left + done) done" : size
    }
}
