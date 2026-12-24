import Foundation
import Testing
@testable import ADHOUSEDCore

/// Phrases use the language and time zone of the iPhone, so these tests do too.
@Suite("Facts about a chore, in words")
@MainActor
struct ChorePhraseTests {
    private let calendar = Calendar.current
    /// Noon on a Thursday.
    private let now = TestTime.date("2026-12-24 12:00", in: .current)

    private func day(_ days: Int, hour: Int = 12) -> Date {
        let day = calendar.date(byAdding: .day, value: days, to: calendar.startOfDay(for: now)) ?? now
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day) ?? day
    }

    private func due(_ chore: ChoreTask) -> String {
        let freshness = FreshnessCalculator.snapshot(for: chore, now: now, calendar: calendar)
        return ChorePhrase.due(for: chore, freshness: freshness, now: now, calendar: calendar)
    }

    private func chore(every days: Int = 7, lastDone: Date?) -> ChoreTask {
        ChoreTask(householdID: UUID(), title: "Wash bedsheets", intervalCount: days, lastCompletedAt: lastDone)
    }

    // MARK: How often

    @Test("Intervals read the way people say them", arguments: [
        (IntervalUnit.days, 1, "Every day"),
        (.days, 2, "Every 2 days"),
        (.days, 7, "Every week"),
        (.days, 10, "Every 10 days"),
        (.days, 14, "Every 2 weeks"),
        (.weeks, 1, "Every week"),
        (.weeks, 3, "Every 3 weeks"),
        (.months, 1, "Every month"),
        (.months, 2, "Every 2 months")
    ])
    func intervals(unit: IntervalUnit, count: Int, phrase: String) {
        #expect(ChorePhrase.interval(unit: unit, count: count) == phrase)
    }

    @Test("Every kind of schedule has its own words")
    func schedules() {
        let chore = chore(lastDone: nil)
        #expect(ChorePhrase.schedule(for: chore, calendar: calendar) == "Every week")
        chore.scheduleMode = .flexibleWhenAble
        #expect(ChorePhrase.schedule(for: chore, calendar: calendar) == "Every week, when you can")
        chore.scheduleMode = .fixedCalendar
        chore.fixedWeekdays = [2]
        #expect(ChorePhrase.schedule(for: chore, calendar: calendar) == "Every \(calendar.shortWeekdaySymbols[1])")
        chore.fixedRuleKind = .monthlyDay
        chore.fixedDayOfMonth = 15
        #expect(ChorePhrase.schedule(for: chore, calendar: calendar) == "On day 15 of each month")
    }

    @Test("Set days are listed by name")
    func weekdays() {
        let names = [calendar.shortWeekdaySymbols[1], calendar.shortWeekdaySymbols[5]]
        #expect(ChorePhrase.weekdays([2, 6], calendar: calendar) == "Every " + names.formatted(.list(type: .and)))
        #expect(ChorePhrase.weekdays([0, 2, 6, 9], calendar: calendar) == ChorePhrase.weekdays([2, 6], calendar: calendar))
        #expect(ChorePhrase.weekdays(Array(1...7), calendar: calendar) == "Every day")
        #expect(ChorePhrase.weekdays([], calendar: calendar) == "No days chosen")
        #expect(ChorePhrase.weekdays([6, 2, 3, 4, 5], calendar: calendar) == "Every weekday")
        #expect(ChorePhrase.weekdays([7, 1], calendar: calendar) == "Every weekend")
    }

    // MARK: When

    @Test("The last time counts in calendar days")
    func lastDone() {
        func phrase(_ date: Date?) -> String { ChorePhrase.lastDone(date, now: now, calendar: calendar) }
        #expect(phrase(nil) == "Not done yet")
        #expect(phrase(day(0, hour: 1)) == "Done today")
        #expect(phrase(day(-1, hour: 23)) == "Done yesterday")
        #expect(phrase(day(-6)) == "Done 6 days ago")
        // Another iPhone's clock may be a little ahead.
        #expect(phrase(now.addingTimeInterval(90)) == "Done today")
    }

    @Test("A chore that waits says since when, without ever sounding late")
    func waiting() {
        #expect(due(chore(lastDone: nil)) == "Due today")
        #expect(due(chore(lastDone: day(-7, hour: 20))) == "Due today")
        #expect(due(chore(lastDone: day(-7, hour: 8))) == "Due today")
        let weekday = day(-2).formatted(.dateTime.weekday(.wide))
        #expect(due(chore(lastDone: day(-9))) == "Ready since \(weekday)")
        #expect(due(chore(lastDone: day(-14))) == "Ready for a while")
    }

    @Test("A chore with time left says when it's next")
    func upcoming() {
        #expect(due(chore(lastDone: day(0, hour: 9))) == "Done today")
        #expect(due(chore(lastDone: day(-6, hour: 22))) == "Due tomorrow")
        #expect(due(chore(lastDone: day(-4))) == "Due in 3 days")
        let date = day(26).formatted(.dateTime.month(.abbreviated).day())
        #expect(due(chore(every: 30, lastDone: day(-4))) == "Due \(date)")
    }

    @Test("Paused chores and those for whenever say so")
    func resting() {
        let paused = chore(lastDone: day(-9))
        paused.pausedUntil = day(0, hour: 18)
        let time = day(0, hour: 18).formatted(date: .omitted, time: .shortened)
        #expect(due(paused) == "Back at \(time)")

        let flexible = chore(lastDone: nil)
        flexible.scheduleMode = .flexibleWhenAble
        #expect(due(flexible) == "Whenever you can")
    }

    @Test("Moments fit into a sentence")
    func moments() {
        func phrase(_ date: Date) -> String { ChorePhrase.moment(date, now: now, calendar: calendar) }
        #expect(phrase(day(0, hour: 18)) == "at \(day(0, hour: 18).formatted(date: .omitted, time: .shortened))")
        #expect(phrase(day(1, hour: 1)) == "tomorrow")
        #expect(phrase(day(2)) == "on \(day(2).formatted(.dateTime.weekday(.wide)))")
        #expect(phrase(day(7)) == "on \(day(7).formatted(.dateTime.month(.abbreviated).day()))")
    }

    // MARK: How much

    @Test("Counts and lengths")
    func amounts() {
        #expect(ChorePhrase.chores(1) == "1 chore")
        #expect(ChorePhrase.chores(4) == "4 chores")
        #expect(ChorePhrase.duration(minutes: 5) == "5 min")
        #expect(ChorePhrase.duration(minutes: 60) == "1 hr")
        #expect(ChorePhrase.duration(minutes: 80) == "1 hr 20 min")
    }

    @Test("How much energy a chore takes has a plain name")
    func energy() {
        #expect(EnergyLevel.allCases.map(\.label) == ["Quick & easy", "Medium", "Big job"])
    }

    @Test("VoiceOver hears lengths written out", .enabled(if: Locale.current.language.languageCode == .english))
    func spokenLengths() {
        #expect(ChorePhrase.spokenDuration(minutes: 1) == "1 minute")
        #expect(ChorePhrase.spokenDuration(minutes: 80) == "1 hour, 20 minutes")
    }
}
