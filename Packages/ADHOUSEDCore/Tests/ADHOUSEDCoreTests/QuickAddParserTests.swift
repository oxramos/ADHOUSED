import Testing
@testable import ADHOUSEDCore

@Suite("Quick add parser")
struct QuickAddParserTests {
    /// A small catalog of its own, so these tests hold when the wording of the real one changes.
    private static let catalog = [
        StarterChoreTemplate(
            id: "vacuum", title: "Vacuum main floors & rugs", iconSymbol: "fanblades.fill", room: .living,
            intervalUnit: .days, intervalCount: 7, energyLevel: .steady, estimatedMinutes: 15, recommendedByDefault: true,
            firstStep: "Plug in the vacuum"
        ),
        StarterChoreTemplate(
            id: "plants", title: "Water houseplants", iconSymbol: "leaf.fill", room: .petsAndPlants,
            intervalUnit: .days, intervalCount: 6, estimatedMinutes: 5, firstStep: "Fill the watering can"
        ),
        StarterChoreTemplate(
            id: "windows", title: "Open windows & air out bedroom", iconSymbol: "wind", room: .bedroom,
            intervalUnit: .days, intervalCount: 2, estimatedMinutes: 2, firstStep: "Unlatch one window"
        ),
        StarterChoreTemplate(
            id: "bins", title: "Roll bins out for pickup", iconSymbol: "arrow.up.bin.fill", room: .entryAndTrash,
            scheduleMode: .fixedCalendar, fixedWeekdays: [3], estimatedMinutes: 4, suggestedNagMinutes: 30,
            suggestedTier: .cutoffSystemAlarm, firstStep: "Slip on shoes by the door"
        ),
        StarterChoreTemplate(
            id: "mail", title: "Sort mail & tidy entryway shoes", iconSymbol: "envelope.open.fill", room: .entryAndTrash,
            intervalUnit: .days, intervalCount: 4, estimatedMinutes: 3, firstStep: "Recycle the flyers"
        ),
        StarterChoreTemplate(
            id: "pills", title: "Refill weekly pill organizer", iconSymbol: "pills.fill", room: .general,
            intervalUnit: .days, intervalCount: 7, estimatedMinutes: 4, firstStep: "Open all seven compartments"
        )
    ]

    private func parse(_ line: String) -> QuickAddDraft {
        QuickAddParser.parse(line, memberNames: ["Sam", "Mary Ann", "Zoë"], ownName: "Alex", templates: Self.catalog)
    }

    // MARK: How often

    @Test("Understands how often something comes round", arguments: [
        ("Mop daily", 1, IntervalUnit.days),
        ("Mop every day", 1, .days),
        ("Mop every single day", 1, .days),
        ("Mop each night", 1, .days),
        ("Mop every morning and evening", 1, .days),
        ("Mop every 3 days", 3, .days),
        ("Mop every 3d", 3, .days),
        ("Mop every ten days", 10, .days),
        ("Mop every few days", 3, .days),
        ("Mop every 2-3 days", 3, .days),
        ("Mop every other day", 2, .days),
        ("Mop weekly", 1, .weeks),
        ("Mop every week", 1, .weeks),
        ("Mop once a week", 1, .weeks),
        ("Mop every other week", 2, .weeks),
        ("Mop every second week", 2, .weeks),
        ("Mop every 2nd week", 2, .weeks),
        ("Mop every 2 weeks", 2, .weeks),
        ("Mop every 2w", 2, .weeks),
        ("Mop every couple of weeks", 2, .weeks),
        ("Mop once every 2 weeks", 2, .weeks),
        ("Mop every fortnight", 2, .weeks),
        ("Mop bi-weekly", 2, .weeks),
        ("Mop every month", 1, .months),
        ("Mop quarterly", 3, .months),
        ("Mop every 6 months", 6, .months),
        ("Mop yearly", 12, .months),
        ("Mop every 2 years", 24, .months)
    ])
    func interval(line: String, count: Int, unit: IntervalUnit) {
        let draft = parse(line)
        #expect(draft.title == "Mop")
        #expect(draft.scheduleMode == .rollingFromLastDone)
        #expect(draft.intervalCount == count)
        #expect(draft.intervalUnit == unit)
        #expect(draft.stated == [.schedule])
    }

    @Test("Spreads several times a week, month or year evenly", arguments: [
        ("Mop twice a week", 3, IntervalUnit.days),
        ("Mop three times a week", 2, .days),
        ("Mop 3x/week", 2, .days),
        ("Mop 5 times per week", 1, .days),
        ("Mop twice a day", 1, .days),
        ("Mop twice a month", 2, .weeks),
        ("Mop 3 times a month", 10, .days),
        ("Mop twice a year", 6, .months),
        ("Mop 4 times a year", 3, .months)
    ])
    func timesPerPeriod(line: String, count: Int, unit: IntervalUnit) {
        let draft = parse(line)
        #expect(draft.title == "Mop")
        #expect(draft.intervalCount == count)
        #expect(draft.intervalUnit == unit)
    }

    @Test("Understands set days of the week", arguments: [
        ("Bins out every tuesday", [3]),
        ("Bins out on tuesday", [3]),
        ("Bins out tuesday", [3]),
        ("Tuesday: bins out", [3]),
        ("Every tuesday bins out", [3]),
        ("Bins out every friday night", [6]),
        ("Bins out on mondays and thursdays", [2, 5]),
        ("Bins out mon, wed, fri", [2, 4, 6]),
        ("Bins out mon/wed/fri", [2, 4, 6]),
        ("Bins out every tue + thu", [3, 5]),
        ("Bins out weekdays", [2, 3, 4, 5, 6]),
        ("Bins out every weekday morning", [2, 3, 4, 5, 6]),
        ("Bins out monday to friday", [2, 3, 4, 5, 6]),
        ("Bins out mon-fri", [2, 3, 4, 5, 6]),
        ("Bins out friday to sunday", [1, 6, 7]),
        ("Bins out on weekends", [1, 7]),
        ("Bins out weekends", [1, 7]),
        ("Bins out every weekend", [7]),
        ("Bins out once a week on sunday", [1]),
        ("Bins out every day except sunday", [2, 3, 4, 5, 6, 7])
    ])
    func weekdays(line: String, days: [Int]) {
        let draft = parse(line)
        #expect(draft.title == "Bins out")
        #expect(draft.scheduleMode == .fixedCalendar)
        #expect(draft.fixedRuleKind == .weeklyDays)
        #expect(draft.fixedWeekdays == days)
        #expect(draft.stated.contains(.schedule))
    }

    @Test("Understands a set day of the month", arguments: [
        ("Pay rent every 1st", 1),
        ("Pay rent on the 1st", 1),
        ("Pay rent on the 15th", 15),
        ("Pay rent on the 1st of every month", 1),
        ("Pay rent every month on the 5th", 5),
        ("Pay rent monthly on the 15th", 15),
        ("Pay rent on day 5 of the month", 5),
        ("Pay rent on the first of the month", 1),
        ("Pay rent on the 31st", 28),
        ("Pay rent on the last day of the month", 28)
    ])
    func dayOfMonth(line: String, day: Int) {
        let draft = parse(line)
        #expect(draft.title == "Pay rent")
        #expect(draft.scheduleMode == .fixedCalendar)
        #expect(draft.fixedRuleKind == .monthlyDay)
        #expect(draft.fixedDayOfMonth == day)
    }

    @Test("Counts rarer set days from the first time", arguments: [
        ("Bulk pickup every other tuesday", 2, IntervalUnit.weeks, 3),
        ("Bulk pickup every 2 weeks on tuesday", 2, .weeks, 3),
        ("Bulk pickup every first saturday of the month", 1, .months, 7),
        ("Bulk pickup on the 1st and 3rd friday", 2, .weeks, 6)
    ])
    func rareWeekdays(line: String, count: Int, unit: IntervalUnit, firstDay: Int) {
        let draft = parse(line)
        #expect(draft.title == "Bulk pickup")
        #expect(draft.scheduleMode == .rollingFromLastDone)
        #expect(draft.intervalCount == count)
        #expect(draft.intervalUnit == unit)
        #expect(draft.firstDue == .weekday(firstDay))
    }

    @Test("Understands chores without a deadline", arguments: [
        ("Clean gutters whenever", 1, IntervalUnit.weeks),
        ("Clean gutters whenever I can", 1, .weeks),
        ("Clean gutters when able", 1, .weeks),
        ("Clean gutters, no rush", 1, .weeks),
        ("Clean gutters every 2 months when I have time", 2, .months)
    ])
    func whenever(line: String, count: Int, unit: IntervalUnit) {
        let draft = parse(line)
        #expect(draft.title == "Clean gutters")
        #expect(draft.scheduleMode == .flexibleWhenAble)
        #expect(draft.intervalCount == count)
        #expect(draft.intervalUnit == unit)
    }

    // MARK: How long

    @Test("Understands how long something takes", arguments: [
        ("Clean the garage 15 min", 15),
        ("Clean the garage for 10 min", 10),
        ("Clean the garage 20m", 20),
        ("Clean the garage about 20 minutes or so", 20),
        ("Clean the garage twenty five minutes", 25),
        ("Clean the garage 10-15 min", 15),
        ("Clean the garage 1 hour", 60),
        ("Clean the garage an hour", 60),
        ("Clean the garage half an hour", 30),
        ("Clean the garage for an hour and a half", 90),
        ("Clean the garage 1.5 hours", 90),
        ("Clean the garage 1h 30m", 90),
        ("Clean the garage 1h30", 90),
        ("Clean the garage 2 hours and 15 minutes", 135),
        ("Clean the garage 20 hours", 480)
    ])
    func duration(line: String, minutes: Int) {
        let draft = parse(line)
        #expect(draft.title == "Clean the garage")
        #expect(draft.estimatedMinutes == minutes)
        #expect(draft.energyLevel == (minutes > 15 ? .deepClean : .steady))
        #expect(draft.stated.contains(.duration))
    }

    @Test("Leaves other times in the name", arguments: [
        "Check pasta in 10 min", "Drink water every 2 hours", "Mop 0 min", "Mop 99999999999999999999 min"
    ])
    func otherTimes(line: String) {
        let draft = parse(line)
        #expect(draft.title == line)
        #expect(!draft.stated.contains(.duration))
    }

    // MARK: Reminders

    @Test("Understands alarms", arguments: [
        ("Take pills with alarm at 8pm", 20, 0),
        ("Take pills with an alarm at 8 pm", 20, 0),
        ("Take pills alarm at 8", 20, 0),
        ("Take pills alarm at 8:30", 20, 30),
        ("Take pills alarm 20:15", 20, 15),
        ("Take pills alarm at 08:30", 8, 30),
        ("Take pills alarm at 7 a.m.", 7, 0),
        ("Take pills alarm at noon", 12, 0),
        ("Take pills at 9pm with an alarm", 21, 0),
        ("Take pills, set an alarm for 9pm", 21, 0),
        ("Take pills, remind me at 9am", 9, 0),
        ("Take pills with alarm", 20, 0),
        ("Take pills every morning with alarm at 7", 7, 0),
        ("Take pills alarm at 7 every morning", 7, 0),
        ("Take pills every morning with alarm", 9, 0)
    ])
    func alarm(line: String, hour: Int, minute: Int) {
        let draft = parse(line)
        #expect(draft.title == "Take pills")
        #expect(draft.reminderStyle == .cutoffSystemAlarm)
        #expect(draft.alarmMinutes == hour * 60 + minute)
        #expect(draft.remindersEnabled)
        #expect(draft.stated.contains(.reminder))
    }

    @Test("An alarm can be the chore itself", arguments: ["Test the smoke alarm", "Set alarm for 7am", "Check the alarm at noon"])
    func alarmInName(line: String) {
        let draft = parse(line)
        #expect(draft.title == line)
        #expect(draft.reminderStyle == .gentlePings)
    }

    @Test("Understands other wishes for reminders")
    func reminders() {
        #expect(!parse("Mop, no reminders").remindersEnabled)
        #expect(!parse("Mop without reminders every week").remindersEnabled)
        #expect(parse("Mop with sticky reminders").reminderStyle == .stickyLiveActivity)
        #expect(parse("Mop remind me every 30 minutes").reminderIntervalMinutes == 30)
        #expect(parse("Mop remind me every 2 hours").reminderIntervalMinutes == 120)
        #expect(["Mop, no reminders", "Mop with sticky reminders", "Mop remind me every hour"].allSatisfy { parse($0).title == "Mop" })
    }

    // MARK: People and the first time

    @Test("Understands who a chore is for", arguments: [
        ("Clean the fridge for Sam", "Sam"),
        ("Clean the fridge for sam every week", "Sam"),
        ("Clean the fridge @Sam", "Sam"),
        ("Clean the fridge, Sam’s turn", "Sam"),
        ("Clean the fridge for mary ann, 10 min", "Mary Ann"),
        ("Clean the fridge for Zoe", "Zoë"),
        ("Clean the fridge for me", "Alex")
    ])
    func person(line: String, name: String) {
        let draft = parse(line)
        #expect(draft.title == "Clean the fridge")
        #expect(draft.memberName == name)
        #expect(draft.stated.contains(.person))
    }

    @Test("Keeps names that aren't about whose chore it is", arguments: [
        "Buy samosas", "Make lunch for Sam's class", "Cook for Sam and Zoe", "Pick up Sam", "Call for my mom", "Clean Sam's room"
    ])
    func personInName(line: String) {
        let draft = parse(line)
        #expect(draft.title == line)
        #expect(draft.memberName == nil)
    }

    @Test("Understands taking turns", arguments: [
        "Clean the fridge take turns", "Clean the fridge weekly, taking turns", "Clean the fridge weekly and take turns"
    ])
    func takeTurns(line: String) {
        let draft = parse(line)
        #expect(draft.title == "Clean the fridge")
        #expect(draft.wantsTakeTurns)
        #expect(draft.memberName == nil)
    }

    @Test("Understands when it's first due", arguments: [
        ("Mop today", QuickAddDraft.FirstDue.today),
        ("Mop tomorrow", .tomorrow),
        ("Mop every week starting tomorrow", .tomorrow),
        ("Mop this weekend", .thisWeekend),
        ("Mop weekly from monday", .weekday(2)),
        ("Mop next friday", .weekday(6)),
        ("Mop every week, just did it", .justDone),
        ("Mop weekly. I just did it", .justDone)
    ])
    func firstDue(line: String, expected: QuickAddDraft.FirstDue) {
        let draft = parse(line)
        #expect(draft.title == "Mop")
        #expect(draft.firstDue == expected)
        #expect(draft.scheduleMode == .rollingFromLastDone)
        #expect(draft.stated.contains(.firstDue))
    }

    // MARK: The name

    @Test("Removes what was understood and nothing else", arguments: [
        ("vacuum the Stairs EVERY Week, 15 MIN", "Vacuum the Stairs"),
        ("Clean bathroom (10 min) every friday", "Clean bathroom"),
        ("Clean bathroom - weekly - 20 min", "Clean bathroom"),
        ("Water the plants. Every day.", "Water the plants"),
        ("Wash car, every month, and wax it", "Wash car and wax it"),
        ("Mop every week and dust", "Mop and dust"),
        ("Remind me to water the garden every sunday", "Water the garden"),
        ("Every day I need to make the bed", "Make the bed"),
        ("Take 10 minutes to tidy the desk", "Tidy the desk"),
        ("Turn lights off every evening", "Turn lights off"),
        ("Clean 2nd bathroom every week", "Clean 2nd bathroom"),
        ("Vacuum on the 2nd floor weekly", "Vacuum on the 2nd floor"),
        ("Sit in the sun every day", "Sit in the sun"),
        ("Pack bag for tomorrow every night", "Pack bag for tomorrow"),
        ("Prepare tomorrow's clothes daily", "Prepare tomorrow's clothes"),
        ("Prep for monday every sunday", "Prep for monday"),
        ("Wipe the mirror whenever it's dirty", "Wipe the mirror whenever it's dirty"),
        ("Sunday roast prep", "Sunday roast prep"),
        ("IKEA run every month", "IKEA run"),
        ("iPhone backup every week", "iPhone backup"),
        ("Mop every", "Mop"),
        ("every week", "Every week")
    ])
    func title(line: String, title: String) {
        #expect(parse(line).title == title)
    }

    @Test("Odd input still gives a name", arguments: ["🧹", "!!!", "15 min", "every", "for", "@", "1st", "(", "’", "every 0 days"])
    func oddInput(line: String) {
        #expect(!parse(line).title.isEmpty)
    }

    @Test("Nothing typed gives nothing", arguments: ["", "   ", "\n"])
    func emptyInput(line: String) {
        #expect(parse(line) == QuickAddDraft())
    }

    // MARK: Where it is

    @Test("Finds the room", arguments: [
        ("Clean the oven", RoomCategory.kitchen),
        ("Do the dishes", .kitchen),
        ("Vacuum the bedroom", .bedroom),
        ("Scrub toilet bowl", .bathroom),
        ("Wash dog bed", .petsAndPlants),
        ("Fold towels", .laundry),
        ("Clean laundry room", .laundry),
        ("Wipe coffee table", .living),
        ("Take out garbage", .entryAndTrash),
        ("Pay the water bill", .general)
    ])
    func room(line: String, room: RoomCategory) {
        #expect(parse(line).room == room)
    }

    @Test("Never finds a word inside another word", arguments: [
        "Company clean up", "Catch the bus", "Update the panel", "Spot check", "Contact school", "Carpool rota", "Think it over"
    ])
    func wholeWordsOnly(line: String) {
        let draft = parse(line)
        #expect(draft.room == .general)
        #expect(draft.iconSymbol == "sparkles")
        #expect(draft.title == line)
    }

    // MARK: The catalog

    @Test("Fills in what the catalog knows about the same chore")
    func sameChore() {
        let plants = parse("water the plants")
        #expect(plants.title == "Water the plants")
        #expect(plants.firstStep == "Fill the watering can")
        #expect(plants.intervalCount == 6)
        #expect(plants.stated.isEmpty)

        let rarely = parse("Water plants every 2 weeks 10 min")
        #expect(rarely.firstStep == "Fill the watering can")
        #expect(rarely.intervalUnit == .weeks)
        #expect(rarely.estimatedMinutes == 10)
    }

    @Test("Doesn't borrow a first step that wouldn't fit", arguments: [
        "Pay the water bill", "Drink water", "Clean windows", "Tidy shoes", "Vacuum the stairs", "Vacuum the bedroom", "Clean the bins"
    ])
    func unrelatedChore(line: String) {
        #expect(parse(line).firstStep.isEmpty)
    }

    @Test("Borrows the time from a chore done the same way")
    func similarChore() {
        let stairs = parse("Vacuum the stairs")
        #expect(stairs.estimatedMinutes == 15)
        #expect(stairs.energyLevel == .steady)
        #expect(stairs.room == .living)
    }

    @Test("A guess never sets an alarm or a day, picking from the catalog does")
    func alarmsOnlyWhenAsked() {
        let typed = parse("Bins out for pickup")
        #expect(typed.reminderStyle == .stickyLiveActivity)
        #expect(typed.scheduleMode == .rollingFromLastDone)

        let picked = parse("Roll bins out for pickup")
        #expect(picked.reminderStyle == .cutoffSystemAlarm)
        #expect(picked.fixedWeekdays == [3])
        #expect(picked.stated.contains(.schedule))
    }

    @Test("A name from the catalog stays whole")
    func pickedNames() {
        #expect(parse("Refill weekly pill organizer").title == "Refill weekly pill organizer")

        let changed = parse("Refill weekly pill organizer, every 2 weeks")
        #expect(changed.title == "Refill weekly pill organizer")
        #expect(changed.intervalCount == 2)
        #expect(changed.firstStep == "Open all seven compartments")
        #expect(changed.stated == [.schedule, .duration, .room])
    }

    @Test("Keeps the typed details when a suggestion takes over the name", arguments: [
        ("water", "Water houseplants"),
        ("water every day 15 min", "Water houseplants, every day, 15 min"),
        ("I need to water for Sam tomorrow", "Water houseplants, for Sam, tomorrow"),
        ("15 min water", "Water houseplants, 15 min")
    ])
    func renaming(line: String, renamed: String) {
        let result = QuickAddParser.renaming(line, to: "Water houseplants", memberNames: ["Sam"])
        #expect(result == renamed)
        #expect(parse(result).title == "Water houseplants")
        #expect(parse(result).stated.isSuperset(of: parse(line).stated))
    }

    @Test("Suggests chores while typing")
    func suggestions() {
        func ids(_ line: String, excluding titles: [String] = []) -> [String] {
            QuickAddParser.suggestions(for: line, in: Self.catalog, excluding: titles).map(\.id)
        }
        #expect(ids("vac") == ["vacuum"])
        #expect(ids("clean plants every week") == ["plants"])
        #expect(ids("bedroom") == ["windows"])
        #expect(ids("wat", excluding: ["water the houseplants"]).isEmpty)
        #expect(ids("Water houseplants").isEmpty)
        #expect(ids("Water houseplants every day").isEmpty)
        #expect(ids("vacuum the stairs").isEmpty)
        #expect(ids("v").isEmpty)
        #expect(ids("").isEmpty)
        #expect(ids("s").count <= 3)
    }

    @Test("Doesn't suggest a chore the home has under its old name")
    func suggestionsForOldNames() {
        func ids(excluding titles: [String]) -> [String] {
            QuickAddParser.suggestions(for: "scrub kitchen", excluding: titles).map(\.id)
        }
        #expect(ids(excluding: []).contains("kitchen_sink_scrub"))
        #expect(!ids(excluding: ["Scrub kitchen sink & swap sponge"]).contains("kitchen_sink_scrub"))
    }

    @Test("Recognizes the same name written differently")
    func nameKey() {
        #expect(QuickAddParser.nameKey("Vacuum the stairs") == QuickAddParser.nameKey(" vacuum  Stairs!"))
        #expect(QuickAddParser.nameKey("Clean café table") == QuickAddParser.nameKey("clean cafe tables"))
        #expect(QuickAddParser.nameKey("Clean the bath") != QuickAddParser.nameKey("Clean the bathroom"))
    }

    // MARK: Changes by hand

    @Test("Details picked by hand win over typed ones")
    func overrides() {
        var picked = QuickAddDraft(room: .bathroom)
        picked.intervalUnit = .months
        picked.intervalCount = 2

        var draft = parse("Tidy drawers every week 20 min for Sam")
        draft.take([.schedule, .room], from: picked)
        #expect(draft.scheduleSummary == "Every 2 months")
        #expect(draft.room == .bathroom)
        #expect(draft.iconSymbol == RoomCategory.bathroom.symbolName)
        #expect(draft.estimatedMinutes == 20)
        #expect(draft.memberName == "Sam")
        #expect(draft.stated == [.schedule, .duration, .room, .person])
    }

    @Test("Sums up the schedule in words", arguments: [
        ("Mop every 2 weeks", "Every 2 weeks"),
        ("Mop every month whenever I can", "Every month, when you can"),
        ("Mop on the 15th", "On day 15 of each month")
    ])
    func scheduleSummary(line: String, summary: String) {
        #expect(parse(line).scheduleSummary == summary)
    }
}
