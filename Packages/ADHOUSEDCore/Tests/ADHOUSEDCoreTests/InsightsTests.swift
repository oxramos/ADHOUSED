import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("Insights")
struct InsightsTests {
    private static let home = UUID()
    private static let alex = UUID()
    private static let sam = UUID()

    /// Noon on Thursday, December 24, 2026 in London, where nothing about the clock is surprising in December.
    private static let london = calendar(in: "Europe/London")
    private static let now = date("2026-12-24 12:00", in: london)

    // MARK: Wins per bar

    @Test("A week has one bar per day, oldest first, with empty days kept")
    func winsByDay() {
        let records = [
            Self.win("2026-12-24 08:00"),
            Self.win("2026-12-24 00:00"),
            Self.win("2026-12-22 23:59"),
            Self.win("2026-12-18 00:00"),
            Self.win("2026-12-17 23:59")
        ]
        let bars = Self.bars(.week, records)

        #expect(bars.map(\.total) == [1, 0, 0, 0, 1, 0, 2])
        #expect(bars.first?.start == Self.date("2026-12-18 00:00"))
        #expect(bars.last?.start == Self.date("2026-12-24 00:00"))
        #expect(bars.map(\.includesToday) == [false, false, false, false, false, false, true])
        #expect(bars.allSatisfy { $0.start == $0.lastDay })
    }

    @Test("A month has four bars of seven days, and the last one matches the week's total")
    func winsByWeek() {
        let records = [
            Self.win("2026-12-24 08:00"),
            Self.win("2026-12-18 00:00"),
            Self.win("2026-12-17 23:59"),
            Self.win("2026-12-04 09:00"),
            Self.win("2026-11-27 00:00"),
            Self.win("2026-11-26 23:59")
        ]
        let bars = Self.bars(.month, records)
        let recap = InsightsEngine.weeklyWins(tasks: [], completions: records, now: Self.now, calendar: Self.london)

        #expect(bars.map(\.total) == [1, 1, 1, 2])
        #expect(bars.last?.total == recap.totalWinsThisWeek)
        #expect(bars.first?.start == Self.date("2026-11-27 00:00"))
        #expect(bars.first?.lastDay == Self.date("2026-12-03 00:00"))
        #expect(bars.last?.lastDay == Self.date("2026-12-24 00:00"))
        #expect(bars.map(\.includesToday) == [false, false, false, true])
    }

    @Test("People keep their order in every bar, and wins by someone who left come last")
    func sharesPerPerson() {
        let records = [
            Self.win("2026-12-24 08:00", by: Self.sam),
            Self.win("2026-12-24 08:10", by: Self.sam),
            Self.win("2026-12-24 08:20", by: UUID()),
            Self.win("2026-12-24 08:30", by: nil),
            Self.win("2026-12-24 08:40", by: Self.alex),
            Self.win("2026-12-23 08:00", by: Self.sam)
        ]
        let bars = InsightsEngine.winsByPeriod(
            .week,
            completions: records,
            memberIDs: [Self.alex, Self.sam],
            now: Self.now,
            calendar: Self.london
        )

        #expect(bars[6].shares == [
            .init(memberID: Self.alex, count: 1),
            .init(memberID: Self.sam, count: 2),
            .init(memberID: nil, count: 2)
        ])
        #expect(bars[5].shares == [.init(memberID: Self.sam, count: 1)])
        #expect(bars[4].shares.isEmpty)
    }

    @Test("A win from an iPhone whose clock runs ahead counts for today")
    func winFromTheFuture() {
        let bars = InsightsEngine.winsByPeriod(
            .week,
            completions: [Self.win("2026-12-25 00:03")],
            memberIDs: [],
            now: Self.date("2026-12-24 23:58"),
            calendar: Self.london
        )
        #expect(bars.map(\.total) == [0, 0, 0, 0, 0, 0, 1])
    }

    @Test("Bars start at the first moment of a day, also around clock changes", arguments: [
        // Clocks go forward on March 8 and back on November 1.
        ("America/New_York", "2026-03-10 09:00"),
        ("America/New_York", "2026-11-03 09:00"),
        // Clocks skip midnight itself on September 6, so that day starts at one.
        ("America/Santiago", "2026-09-08 09:00")
    ])
    func barsAcrossClockChanges(zone: String, now: String) {
        let calendar = Self.calendar(in: zone)
        let today = Self.date(now, in: calendar)
        let noons = (0..<28).compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
        let records = noons.map { CompletionRecord(taskID: UUID(), householdID: Self.home, completedAt: $0) }

        for span in WinsSpan.allCases {
            let bars = InsightsEngine.winsByPeriod(
                span,
                completions: records,
                memberIDs: [],
                now: today,
                calendar: calendar
            )
            #expect(bars.allSatisfy { $0.total == span.daysPerBar })
            #expect(bars.allSatisfy { $0.start == calendar.startOfDay(for: $0.start) })
            #expect(bars.last?.lastDay == calendar.startOfDay(for: today))
        }
    }

    // MARK: Who did what

    @Test("Highlights list each person's chores from most to least frequent, in the order of the people")
    func highlights() {
        let dishes = UUID(), laundry = UUID(), trash = UUID()
        let records = [
            Self.win("2026-12-24 08:00", of: trash, by: Self.sam),
            Self.win("2026-12-23 08:00", of: laundry, by: Self.sam),
            Self.win("2026-12-22 08:00", of: dishes, by: Self.sam),
            Self.win("2026-12-21 08:00", of: dishes, by: Self.sam),
            Self.win("2026-12-10 08:00", of: laundry, by: Self.alex)
        ]
        let highlights = InsightsEngine.weeklyHighlights(
            memberIDs: [Self.alex, Self.sam],
            completions: records,
            now: Self.now,
            calendar: Self.london
        )

        #expect(highlights.map(\.memberID) == [Self.alex, Self.sam])
        #expect(highlights[0].choreIDs.isEmpty)
        #expect(highlights[1].choreIDs == [dishes, trash, laundry])
    }

    // MARK: History

    @Test("History groups wins by day and says when there is more")
    func history() {
        let records = [
            Self.win("2026-12-24 08:00"),
            Self.win("2026-12-24 07:00"),
            Self.win("2026-12-20 23:59"),
            Self.win("2026-12-20 00:00"),
            Self.win("2026-12-01 12:00")
        ]

        let recent = InsightsEngine.history(of: records, days: 2, calendar: Self.london)
        #expect(recent.days.map(\.start) == [Self.date("2026-12-24 00:00"), Self.date("2026-12-20 00:00")])
        #expect(recent.days.map(\.records.count) == [2, 2])
        #expect(recent.days.first?.records.first?.id == records[0].id)
        #expect(recent.hasOlderDays)

        let everything = InsightsEngine.history(of: records, days: 3, calendar: Self.london)
        #expect(everything.days.count == 3)
        #expect(!everything.hasOlderDays)

        let nothing = InsightsEngine.history(of: [], days: 14, calendar: Self.london)
        #expect(nothing.days.isEmpty)
        #expect(!nothing.hasOlderDays)
    }

    // MARK: Milestones

    @Test("Milestones count every win since the first, and name the chore finished most")
    func milestones() {
        let vacuum = Self.chore("Vacuum rugs", days: 7)
        let dishes = Self.chore("Load the dishwasher", days: 7)
        dishes.isArchived = true
        let records = [
            Self.win("2026-12-24 08:00", of: vacuum.id),
            Self.win("2026-12-23 08:00", of: vacuum.id),
            Self.win("2026-12-22 08:00", of: vacuum.id, isPartial: true),
            Self.win("2026-12-21 08:00", of: dishes.id),
            Self.win("2026-11-02 08:00", of: dishes.id)
        ]
        let milestones = Self.milestones([vacuum, dishes], records)

        #expect(milestones.totalWins == 5)
        #expect(milestones.firstWinAt == Self.date("2026-11-02 08:00"))
        // Two each, because partly done doesn't count here, so the title decides.
        #expect(milestones.mostDoneChore == .init(choreID: dishes.id, count: 2))
    }

    @Test("Doing something once doesn't make it the chore done most")
    func mostDoneNeedsMoreThanOne() {
        let vacuum = Self.chore("Vacuum rugs", days: 7)
        #expect(Self.milestones([vacuum], [Self.win("2026-12-24 08:00", of: vacuum.id)]).mostDoneChore == nil)
        #expect(Self.milestones([vacuum], []) == HomeMilestones(
            totalWins: 0,
            firstWinAt: nil,
            mostDoneChore: nil,
            longestFreshStretch: nil
        ))
    }

    @Test("A room stays fresh from one win to the next as long as nothing waits past its due day")
    func freshStretch() {
        let counters = Self.chore("Wipe the counters", room: .kitchen, days: 5)
        let onTime = ["2026-12-01 20:00", "2026-12-06 08:00", "2026-12-10 08:00"].map { Self.win($0, of: counters.id) }
        // Due again on December 15, fourteen days after the first win.
        #expect(Self.milestones([counters], onTime).longestFreshStretch == .init(room: .kitchen, days: 14))

        // Two days late once. The stretch after that is the longer one, and it's still going.
        let withGap = [
            "2026-12-01 20:00", "2026-12-08 08:00", "2026-12-13 08:00", "2026-12-18 08:00", "2026-12-23 08:00"
        ].map { Self.win($0, of: counters.id) }
        #expect(Self.milestones([counters], withGap).longestFreshStretch == .init(room: .kitchen, days: 16))
    }

    @Test("Every chore of a room has to keep up, from the day it was added")
    func freshStretchOfSeveralChores() {
        let counters = Self.chore("Wipe the counters", room: .kitchen, days: 20)
        let fridge = Self.chore("Clean the fridge", room: .kitchen, days: 5, addedAt: "2026-12-12 09:00")
        let bathroom = Self.chore("Clean the sink", room: .bathroom, days: 6)
        let chores = [counters, fridge, bathroom]
        let records = [
            Self.win("2026-12-02 09:00", of: counters.id),
            Self.win("2026-12-04 09:00", of: bathroom.id)
        ]
        // The fridge was never cleaned, so the kitchen stops being fresh when that chore is added.
        #expect(Self.milestones(chores, records).longestFreshStretch == .init(room: .kitchen, days: 10))

        // Put away or only for whenever there's time, it doesn't hold the kitchen back.
        fridge.isArchived = true
        #expect(Self.milestones(chores, records).longestFreshStretch == .init(room: .kitchen, days: 20))
        fridge.isArchived = false
        fridge.scheduleMode = .flexibleWhenAble
        #expect(Self.milestones(chores, records).longestFreshStretch == .init(room: .kitchen, days: 20))
    }

    @Test("Chores on set days are due on the next of those days")
    func freshStretchOnSetDays() {
        // Tuesday and Friday. December 1, 2026 is a Tuesday.
        let trash = Self.chore("Take out the trash", room: .entryAndTrash, days: 1)
        trash.scheduleMode = .fixedCalendar
        trash.fixedWeekdays = [3, 6]
        let weekly = ["2026-12-01 09:00", "2026-12-04 09:00", "2026-12-08 09:00"].map { Self.win($0, of: trash.id) }
        #expect(Self.milestones([trash], weekly).longestFreshStretch == .init(room: .entryAndTrash, days: 10))

        let filters = Self.chore("Change the filter", room: .laundry, days: 1)
        filters.scheduleMode = .fixedCalendar
        filters.fixedRuleKind = .monthlyDay
        filters.fixedDayOfMonth = 15
        let monthly = ["2026-10-15 09:00", "2026-11-14 09:00"].map { Self.win($0, of: filters.id) }
        #expect(Self.milestones([filters], monthly).longestFreshStretch == .init(room: .laundry, days: 31))
    }

    @Test("A room that was fresh for a day or two isn't a milestone yet")
    func shortStretch() {
        let counters = Self.chore("Wipe the counters", room: .kitchen, days: 2)
        #expect(Self.milestones([counters], [Self.win("2026-12-20 09:00", of: counters.id)]).longestFreshStretch == nil)
    }

    // MARK: Wording

    @Test("The week in words", arguments: [
        (0, 0, "A quiet week", "Whenever you're ready, the next one counts."),
        (1, 1, "1 win", "This week, about 1 minute. Every one counts."),
        (3, 12, "3 wins", "This week, about 12 minutes. Every one counts."),
        (12, 60, "12 wins", "This week, about 1 hour"),
        (12, 78, "12 wins", "This week, about 1 hour 20 minutes"),
        (40, 184, "40 wins", "This week, about 3 hours 5 minutes")
    ])
    func recapWording(wins: Int, minutes: Int, headline: String, subheadline: String) {
        let recap = WeeklyWinsRecap(
            totalWinsThisWeek: wins,
            partialWinsThisWeek: 0,
            totalFocusMinutesThisWeek: minutes,
            freshestRoom: nil
        )
        #expect(recap.headline == headline)
        #expect(recap.subheadline == subheadline)
    }

    @Test("A slower rhythm is suggested in the same words the schedule uses")
    func cadenceWording() throws {
        let vacuum = Self.chore("Vacuum rugs", days: 7)
        let everyTenDays = ["2026-11-24 09:00", "2026-12-04 09:00", "2026-12-14 09:00", "2026-12-24 09:00"]
            .map { Self.win($0, of: vacuum.id) }
        let usual = try #require(InsightsEngine.adaptiveCadence(
            for: vacuum,
            completions: everyTenDays,
            deferrals: [],
            now: Self.now
        ))
        #expect(usual.suggestedIntervalDays == 10)
        #expect(usual.promptText == "You usually do this every 10 days. Change it from every week?")

        let postponed = (1...4).map { day in
            DeferralEvent(
                taskID: vacuum.id,
                householdID: Self.home,
                deferredAt: Self.now.addingTimeInterval(-Double(day) * 86_400)
            )
        }
        let moving = try #require(InsightsEngine.adaptiveCadence(
            for: vacuum,
            completions: [],
            deferrals: postponed,
            now: Self.now
        ))
        #expect(moving.promptText == "This one keeps moving. Change it from every week to every 11 days?")
    }

    @Test("A learned length is suggested after three timed runs, not for one long afternoon")
    func learnedDurationWording() throws {
        let vacuum = Self.chore("Vacuum rugs", days: 7)
        let runs = [540, 545, 2_400].enumerated().map { index, seconds in
            Self.win("2026-12-\(20 + index) 09:00", of: vacuum.id, seconds: seconds)
        }
        #expect(InsightsEngine.learnedDuration(for: vacuum, completions: Array(runs.prefix(2))) == nil)
        let learned = try #require(InsightsEngine.learnedDuration(for: vacuum, completions: runs))
        #expect(learned.suggestedMinutes == 9)
        #expect(learned.summaryBadge == "Usually takes you 9 minutes")
    }
}

// MARK: - Building blocks

private extension InsightsTests {
    static func calendar(in zone: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone) ?? .gmt
        return calendar
    }

    /// Reads "2026-12-24 08:00" on the clock of the given calendar.
    static func date(_ text: String, in calendar: Calendar = london) -> Date {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.date(from: text) ?? .distantPast
    }

    static func win(
        _ when: String,
        of choreID: UUID = UUID(),
        by memberID: UUID? = nil,
        seconds: Int? = nil,
        isPartial: Bool = false
    ) -> CompletionRecord {
        CompletionRecord(
            taskID: choreID,
            householdID: home,
            completedAt: date(when),
            completedByMemberID: memberID,
            sprintSecondsElapsed: seconds,
            isPartial: isPartial
        )
    }

    static func chore(
        _ title: String,
        room: RoomCategory = .living,
        days: Int,
        addedAt: String = "2026-01-01 09:00"
    ) -> ChoreTask {
        ChoreTask(householdID: home, title: title, room: room, intervalCount: days, createdAt: date(addedAt))
    }

    static func bars(_ span: WinsSpan, _ records: [CompletionRecord]) -> [WinsPeriod] {
        InsightsEngine.winsByPeriod(span, completions: records, memberIDs: [], now: now, calendar: london)
    }

    static func milestones(_ chores: [ChoreTask], _ records: [CompletionRecord]) -> HomeMilestones {
        InsightsEngine.milestones(tasks: chores, completions: records, now: now, calendar: london)
    }
}
