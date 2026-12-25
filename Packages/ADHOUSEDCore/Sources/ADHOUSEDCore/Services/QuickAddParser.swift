import Foundation

/// A new chore as understood from one typed line. Quick add shows it as chips, and the editor can start from it.
public struct QuickAddDraft: Equatable, Sendable {
    /// The parts that can be typed, picked by hand or left to a sensible guess.
    public enum Detail: CaseIterable, Sendable {
        case schedule, duration, room, person, reminder, firstDue
    }

    /// When a new chore comes up for the first time.
    public enum FirstDue: Hashable, Sendable {
        case today
        case tomorrow
        case thisWeekend
        /// The next such day of the week, 1 (Sunday) to 7 (Saturday).
        case weekday(Int)
        /// It was done just now, so the wait until the next time starts here.
        case justDone
    }

    public var title: String
    public var room: RoomCategory
    public var iconSymbol: String

    public var scheduleMode = ScheduleMode.rollingFromLastDone
    public var intervalUnit = IntervalUnit.weeks
    public var intervalCount = 1
    public var fixedRuleKind = FixedCalendarRuleKind.weeklyDays
    /// For a chore on set days of the week, 1 (Sunday) to 7 (Saturday).
    public var fixedWeekdays: [Int] = []
    /// For a chore on a set day of the month, 1 to 28.
    public var fixedDayOfMonth = 1
    public var firstDue = FirstDue.today

    public var estimatedMinutes = 5
    public var energyLevel = EnergyLevel.lowSpoons
    public var firstStep = ""

    /// The person the chore belongs to, spelled the way the home spells the name.
    public var memberName: String?
    public var wantsTakeTurns = false

    public var remindersEnabled = true
    public var reminderStyle = ReminderIntensityTier.gentlePings
    public var reminderIntervalMinutes = 60
    /// When the alarm rings, in minutes after midnight.
    public var alarmMinutes = 20 * 60

    /// What was typed or picked, as opposed to filled in with a guess.
    public var stated: Set<Detail> = []

    public init(title: String = "", room: RoomCategory = .general) {
        self.title = title
        self.room = room
        iconSymbol = Self.defaultIcon(for: room)
    }

    /// Everything the catalog knows about a chore.
    public init(template: StarterChoreTemplate) {
        self.init(title: template.title, room: template.room)
        iconSymbol = template.iconSymbol
        scheduleMode = template.scheduleMode
        intervalUnit = template.intervalUnit
        intervalCount = template.intervalCount
        fixedWeekdays = template.scheduleMode == .fixedCalendar ? template.fixedWeekdays : []
        estimatedMinutes = template.estimatedMinutes
        energyLevel = template.energyLevel
        firstStep = template.firstStep
        reminderStyle = template.suggestedTier
        reminderIntervalMinutes = template.suggestedNagMinutes
        stated = [.schedule, .duration, .room]
    }

    /// "Every week", "Every Tue and Fri", "On day 15 of each month" or "Every 2 weeks, when you can".
    public var scheduleSummary: String {
        let interval = ChorePhrase.interval(unit: intervalUnit, count: intervalCount)
        return switch (scheduleMode, fixedRuleKind) {
        case (.rollingFromLastDone, _): interval
        case (.flexibleWhenAble, _): interval + ", when you can"
        case (.fixedCalendar, .weeklyDays): ChorePhrase.weekdays(fixedWeekdays)
        case (.fixedCalendar, .monthlyDay): "On day \(fixedDayOfMonth) of each month"
        }
    }

    /// Takes over details from another draft, so what was picked by hand survives further typing.
    public mutating func take(_ details: Set<Detail>, from other: QuickAddDraft) {
        for detail in details {
            switch detail {
            case .schedule:
                scheduleMode = other.scheduleMode
                intervalUnit = other.intervalUnit
                intervalCount = other.intervalCount
                fixedRuleKind = other.fixedRuleKind
                fixedWeekdays = other.fixedWeekdays
                fixedDayOfMonth = other.fixedDayOfMonth
            case .duration:
                estimatedMinutes = other.estimatedMinutes
                energyLevel = other.energyLevel
            case .room:
                if iconSymbol == Self.defaultIcon(for: room) {
                    iconSymbol = Self.defaultIcon(for: other.room)
                }
                room = other.room
            case .person:
                memberName = other.memberName
                wantsTakeTurns = other.wantsTakeTurns
            case .reminder:
                remindersEnabled = other.remindersEnabled
                reminderStyle = other.reminderStyle
                reminderIntervalMinutes = other.reminderIntervalMinutes
                alarmMinutes = other.alarmMinutes
            case .firstDue:
                firstDue = other.firstDue
            }
        }
        stated.formUnion(details)
    }

    /// The icon of a chore nothing more specific is known about.
    fileprivate static func defaultIcon(for room: RoomCategory) -> String {
        room == .general ? "sparkles" : room.symbolName
    }
}

/// Turns a line such as "Vacuum the stairs every week, 15 min" into a chore. Only whole words count, and whatever isn't
/// understood stays in the name.
public enum QuickAddParser {
    /// - Parameters:
    ///   - memberNames: The people in the home, so "for Sam" can be understood.
    ///   - ownName: The person typing, so "for me" can be understood.
    ///   - templates: Known chores that fill in what wasn't typed.
    public static func parse(
        _ rawInput: String,
        memberNames: [String] = [],
        ownName: String? = nil,
        templates: [StarterChoreTemplate] = StarterCatalog.allTemplates
    ) -> QuickAddDraft {
        let line = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let picked = templates
            .filter { line.startsWithName($0.title) }
            .max { $0.title.count < $1.title.count }

        // A name picked from the catalog stays whole, even when it contains words like "weekly".
        let reader = LineReader(line, after: picked?.title.count ?? 0, memberNames: memberNames, ownName: ownName)
        var draft: QuickAddDraft
        if let picked, picked.title.count == reader.name.count {
            draft = QuickAddDraft(template: picked)
        } else {
            draft = ChoreTopic(name: reader.name, templates: templates).draft
            draft.title = (reader.name.isEmpty ? line : reader.name).capitalizingFirstLetter
        }
        reader.apply(to: &draft)
        return draft
    }

    /// The same line about another chore: "vac every day 15 min" becomes "Vacuum the floors, every day, 15 min".
    public static func renaming(
        _ rawInput: String,
        to title: String,
        memberNames: [String] = [],
        ownName: String? = nil
    ) -> String {
        let line = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let reader = LineReader(line, memberNames: memberNames, ownName: ownName)
        return ([title] + reader.details.map { String(line[$0]) }).joined(separator: ", ")
    }

    /// Catalog chores that fit what has been typed so far, best first, without the ones the home already has.
    public static func suggestions(
        for rawInput: String,
        in templates: [StarterChoreTemplate] = StarterCatalog.allTemplates,
        excluding existingTitles: [String] = [],
        limit: Int = 3
    ) -> [StarterChoreTemplate] {
        let line = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = LineReader(line).name
        let typed = ChoreWords.searchTerms(in: name)
        guard typed.joined().count >= 2 else { return [] }

        let known = Set((existingTitles + [line, name]).map(nameKey))
        let ranked = templates.compactMap { template -> (template: StarterChoreTemplate, rank: Int)? in
            let title = ChoreWords.all(in: template.title)
            let room = ChoreWords.all(in: template.room.title)
            guard typed.allSatisfy({ (title + room).containsPrefix($0) }) else { return nil }
            guard known.isDisjoint(with: StarterCatalog.knownTitles(of: template).map(nameKey)) else { return nil }
            if title.first?.hasPrefix(typed[0]) == true { return (template, 0) }
            return (template, typed.allSatisfy(title.containsPrefix) ? 1 : 2)
        }
        return (0...2).flatMap { rank in ranked.filter { $0.rank == rank } }.prefix(limit).map(\.template)
    }

    /// Names with the same key mean the same chore to a person, like "Vacuum the stairs" and "vacuum stairs".
    public static func nameKey(_ title: String) -> String {
        ChoreWords.all(in: title).filter { !ChoreWords.articles.contains($0) }.joined(separator: " ")
    }

    /// The check-in offers chores by effort. Without a better source, the time a chore takes is a fair guess.
    public static func energyLevel(forMinutes minutes: Int) -> EnergyLevel {
        switch minutes {
        case ...5: .lowSpoons
        case ...15: .steady
        default: .deepClean
        }
    }
}

// MARK: - Reading a line

private struct RepeatInterval {
    var count: Int
    var unit: IntervalUnit

    init(_ count: Int, _ unit: IntervalUnit) {
        self.count = count
        self.unit = unit
    }

    var days: Double { unit.approximateDays(count: count) }

    /// "Twice a week" becomes every 3 days and "twice a month" every 2 weeks. Halves round down, so nothing comes up late.
    func divided(by times: Int) -> RepeatInterval {
        guard times > 1 else { return self }
        if unit == .months, count.isMultiple(of: times) { return RepeatInterval(count / times, .months) }

        let share = days / Double(times)
        let weeks = (share / 7).rounded()
        if unit == .months, weeks >= 1, abs(share - weeks * 7) <= 1 { return RepeatInterval(Int(weeks), .weeks) }
        return RepeatInterval(max(1, Int((share - 0.5).rounded(.up))), .days)
    }
}

private struct LineWord {
    /// Lowercase, without accents and with straight apostrophes.
    let text: String
    let range: Range<String.Index>
    /// What stands between the word before and this one.
    let gap: Substring

    var startsClause: Bool { gap.contains { ",;:()[]|·—".contains($0) } || gap.contains(" -") || gap.contains(" –") }
    var followsHyphen: Bool { gap.contains { "-–".contains($0) } }
    var isNumber: Bool { text.first?.isNumber == true }

    static func words(in line: String, after prefixLength: Int = 0) -> [LineWord] {
        let start = line.index(line.startIndex, offsetBy: prefixLength)
        let pattern = #/\d+(?:st|nd|rd|th)\b|\d+(?:[.,:]\d+)?|[\p{L}\p{M}]+(?:['’][\p{L}\p{M}]+)*|[&+@/]/#.ignoresCase()
        var previousEnd = start
        return line[start...].matches(of: pattern).map { match in
            defer { previousEnd = match.range.upperBound }
            return LineWord(
                text: String(match.output).foldedForComparison,
                range: match.range,
                gap: line[previousEnd..<match.range.lowerBound]
            )
        }
    }
}

/// Walks through the words of a line and picks out the details. The rest is the chore's name.
private struct LineReader {
    private(set) var name = ""
    /// Where in the line the details stand.
    private(set) var details: [Range<String.Index>] = []

    private var interval: RepeatInterval?
    private var weekdays: [Int] = []
    private var dayOfMonth: Int?
    private var isWhenever = false
    private var isForMornings = false
    private var firstDue: QuickAddDraft.FirstDue?
    private var minutes: Int?
    private var memberName: String?
    private var wantsTakeTurns = false
    private var wantsReminders: Bool?
    private var reminderStyle: ReminderIntensityTier?
    private var reminderIntervalMinutes: Int?
    private var alarmTime: ClockTime?

    private var words: [LineWord]
    private var members: [(name: String, words: [String])]
    private var ownName: String?
    private var position = 0
    /// Where the detail being read begins.
    private var phraseStart = 0

    init(_ line: String, after prefixLength: Int = 0, memberNames: [String] = [], ownName: String? = nil) {
        words = LineWord.words(in: line, after: prefixLength)
        members = memberNames.map { ($0, LineWord.words(in: $0).map(\.text)) }
        self.ownName = ownName

        var leadIns: [Range<String.Index>] = []
        var isBeforeName = prefixLength == 0
        while position < words.count {
            phraseStart = position
            if isBeforeName, attempt({ $0.take(anyOf: Vocabulary.leadIns) && !$0.isAtEnd }) {
                leadIns.append(phrase)
            } else if readDetail() {
                details.append(phrase)
            } else {
                position = phraseStart + 1
                isBeforeName = false
            }
        }
        name = line.removing((leadIns + details).sorted { $0.lowerBound < $1.lowerBound })
    }

    /// The words read since the phrase began.
    private var phrase: Range<String.Index> {
        words[phraseStart].range.lowerBound..<words[position - 1].range.upperBound
    }

    private mutating func readDetail() -> Bool {
        attempt { $0.readWhenever() }
            || attempt { $0.readTimesPerPeriod() }
            || attempt { $0.readDayOfMonth() }
            || attempt { $0.readWeekdayOfMonth() }
            || attempt { $0.readInterval() }
            || attempt { $0.readWeekdays() }
            || attempt { $0.readAdverb() }
            || attempt { $0.readAlarm() }
            || attempt { $0.readReminders() }
            || attempt { $0.readFirstDue() }
            || attempt { $0.readPerson() }
            || attempt { $0.readDuration() }
    }

    // MARK: Result

    func apply(to draft: inout QuickAddDraft) {
        applySchedule(to: &draft)
        if let firstDue {
            draft.firstDue = firstDue
            draft.stated.insert(.firstDue)
        }
        if let minutes {
            draft.estimatedMinutes = minutes
            draft.energyLevel = QuickAddParser.energyLevel(forMinutes: minutes)
            draft.stated.insert(.duration)
        }
        if memberName != nil || wantsTakeTurns {
            draft.memberName = memberName
            draft.wantsTakeTurns = wantsTakeTurns
            draft.stated.insert(.person)
        }
        if wantsReminders != nil || reminderStyle != nil || reminderIntervalMinutes != nil {
            draft.remindersEnabled = wantsReminders ?? true
            draft.reminderStyle = reminderStyle ?? draft.reminderStyle
            draft.reminderIntervalMinutes = reminderIntervalMinutes ?? draft.reminderIntervalMinutes
            draft.alarmMinutes = alarmTime?.minutes(isForMornings: isForMornings) ?? (isForMornings ? 9 * 60 : draft.alarmMinutes)
            draft.stated.insert(.reminder)
        }
    }

    private func applySchedule(to draft: inout QuickAddDraft) {
        guard isWhenever || interval != nil || !weekdays.isEmpty || dayOfMonth != nil else { return }
        draft.stated.insert(.schedule)
        draft.intervalUnit = interval?.unit ?? .weeks
        draft.intervalCount = interval?.count ?? 1

        // Set days come round every week or month. Anything rarer, like every other Tuesday, counts from the first time.
        let days = interval?.days ?? 0
        if isWhenever {
            draft.scheduleMode = .flexibleWhenAble
        } else if !weekdays.isEmpty, days <= 7 {
            draft.scheduleMode = .fixedCalendar
            draft.fixedRuleKind = .weeklyDays
            draft.fixedWeekdays = weekdays
        } else if let dayOfMonth, days <= 31 {
            draft.scheduleMode = .fixedCalendar
            draft.fixedRuleKind = .monthlyDay
            draft.fixedDayOfMonth = dayOfMonth
        } else {
            draft.scheduleMode = .rollingFromLastDone
            if let day = weekdays.first {
                draft.firstDue = .weekday(day)
                draft.stated.insert(.firstDue)
            }
        }
    }
}

// MARK: - How often

private extension LineReader {
    mutating func readWhenever() -> Bool {
        guard !isWhenever, take(anyOf: Vocabulary.whenever), isAtBreak else { return false }
        isWhenever = true
        return true
    }

    /// "Once a week", "twice a week", "3 times per month", "5x/week", "once every 2 weeks".
    mutating func readTimesPerPeriod() -> Bool {
        guard interval == nil, let times = takeTimes() else { return false }
        if times == 1, attempt({ $0.readInterval() }) { return true }
        _ = take(["a", "an", "per", "each", "every", "/"])
        guard let period = takePeriod() ?? takeAdverb() else { return false }
        interval = period.divided(by: times)
        return true
    }

    /// "Every 1st", "on the 15th", "the 1st of every month", "on day 5 of the month", "on the 1st and 15th".
    mutating func readDayOfMonth() -> Bool {
        guard dayOfMonth == nil else { return false }
        let opening = takeOne(of: ["every", "each", "on"])
        _ = take(["the"])
        let isSpelledOut = !isAtEnd && !words[position].isNumber
        guard let day = takeDayOfMonth() else { return false }

        var days = 1
        while attempt({ reader in
            guard reader.take(["and", "&", "+"]) || reader.isAtNewClause else { return false }
            _ = reader.take(["the"])
            return reader.takeDayOfMonth() != nil
        }) {
            days += 1
        }
        // "Every second" is the start of "every second week", so it takes more to mean the 2nd of the month.
        let isClear = opening == "on" || (opening != nil && !isSpelledOut)
        guard take(anyOf: Vocabulary.ofTheMonth) || (isClear && isAtBreak) else { return false }

        if days == 1 {
            dayOfMonth = day
        } else {
            interval = RepeatInterval(1, .months).divided(by: days)
        }
        return true
    }

    /// "Every first Saturday", "on the last Friday of the month", "on the 1st and 3rd Tuesday".
    mutating func readWeekdayOfMonth() -> Bool {
        guard weekdays.isEmpty else { return false }
        let opening = takeOne(of: ["every", "each", "on"])
        _ = take(["the"])
        guard let ordinal = takeOne(of: Vocabulary.weekOrdinals) else { return false }
        let isTwice = attempt { $0.take(["and", "&"]) && $0.take(Vocabulary.weekOrdinals) }
        guard let days = takeWeekdays()?.days else { return false }

        // "Every 3rd Tuesday" is every third week, unless the month is mentioned.
        let isMonthly = isTwice || opening == "on" || (opening != nil && ["first", "1st", "last"].contains(ordinal))
        guard take(anyOf: Vocabulary.ofTheMonth) || isMonthly else { return false }
        weekdays = days
        interval = isTwice ? RepeatInterval(2, .weeks) : RepeatInterval(1, .months)
        return true
    }

    /// "Every day", "every 2 weeks", "every other month", "every other Tuesday", "every day except Sunday".
    mutating func readInterval() -> Bool {
        guard interval == nil, take(["every", "each"]) else { return false }
        _ = take(["single"])

        let count = takeCount()
        if let count, let days = takeWeekdays()?.days {
            weekdays = days
            interval = RepeatInterval(count, .weeks)
            return true
        }
        guard var period = takePeriod(allowsLetters: count != nil) else { return false }
        period.count = min(365, max(1, period.count * (count ?? 1)))
        interval = period
        _ = take(anyOf: ["or so"]) || attempt { $0.take(["and", "&"]) && $0.take(Vocabulary.partsOfDay) }
        readExceptions()
        return true
    }

    /// "Every Tuesday", "on Mondays and Thursdays", "mon, wed, fri", "Monday to Friday", "weekdays", "every weekend".
    mutating func readWeekdays() -> Bool {
        guard weekdays.isEmpty else { return false }
        if take(anyOf: ["during the week"]) {
            weekdays = Vocabulary.workdays
            return true
        }
        let isRange = take(["from"])
        let hasOpening = !isRange && take(anyOf: Vocabulary.weekdayOpenings)
        guard let found = takeWeekdays(), !isRange || found.days.count > 1 else { return false }

        // "Sunday roast" and "for Monday" aren't schedules, but "Take out the bins Tuesday" and "Tuesday: bins" are.
        let standsAlone = isAtBreak && !isAfter(Vocabulary.beforeOneTimeDays) && !(phraseStart == 0 && isAtEnd)
        guard hasOpening || found.isSeveral || (found.isFullName && standsAlone) else { return false }
        weekdays = found.days
        return true
    }

    /// "Daily", "weekly", "fortnightly", "quarterly".
    mutating func readAdverb() -> Bool {
        guard interval == nil, let period = takeAdverb() else { return false }
        interval = period
        readExceptions()
        return true
    }

    /// "Except Sunday", right after "every day".
    mutating func readExceptions() {
        guard interval?.days == 1, let excluded = attemptValue({ reader -> [Int]? in
            reader.take(anyOf: Vocabulary.exceptions) ? reader.takeWeekdays()?.days : nil
        }) else { return }
        interval = nil
        weekdays = (1...7).filter { !excluded.contains($0) }
    }
}

// MARK: - First time, length, person and reminders

private extension LineReader {
    /// "Tomorrow", "starting Saturday", "next Monday", "this weekend", "I just did it".
    mutating func readFirstDue() -> Bool {
        guard firstDue == nil else { return false }
        if attempt({ $0.take(anyOf: Vocabulary.justDone) && $0.isAtBreak }) {
            firstDue = .justDone
            return true
        }
        let hasOpening = take(anyOf: Vocabulary.firstDueOpenings)
        guard hasOpening || !isAfter(Vocabulary.beforeOneTimeDays) else { return false }

        if take(["today", "tonight"]) || (hasOpening && take(["now"])) {
            firstDue = .today
        } else if take(["tomorrow"]) {
            firstDue = .tomorrow
        } else if take(anyOf: ["this weekend", "on this weekend"]) {
            firstDue = .thisWeekend
        } else {
            guard take(["next", "this", "coming"]) || hasOpening, let found = takeWeekdays(), !found.isSeveral else { return false }
            firstDue = .weekday(found.days[0])
        }
        _ = take(Vocabulary.partsOfDay)
        return true
    }

    /// "15 min", "for 10 minutes", "about half an hour", "1h 30m", "10-15 min".
    mutating func readDuration() -> Bool {
        guard minutes == nil, !isAfter(Vocabulary.beforeOtherLengths) else { return false }
        while take(anyOf: Vocabulary.lengthOpenings) {}
        guard let length = takeLength() else { return false }
        minutes = min(8 * 60, length)
        _ = take(anyOf: ["or so", "max", "tops", "at most", "long"])
        return true
    }

    /// "For Sam", "Sam's turn", "@Sam", "for me", "take turns".
    mutating func readPerson() -> Bool {
        guard memberName == nil, !wantsTakeTurns else { return false }
        if attempt({ $0.take(anyOf: Vocabulary.takeTurns) && $0.isAtBreak }) {
            wantsTakeTurns = true
            return true
        }
        if let owner = attemptValue({ $0.takeTurnOwner() }) {
            memberName = owner
            return true
        }
        guard take(anyOf: ["for", "by", "@", "assigned to", "assign to", "assign it to"]) else { return false }
        memberName = takeMemberName() ?? (take(["me"]) ? ownName : nil)
        // "Dinner for Sam and Kim" says who eats it.
        let isForSeveral = attempt { $0.take(["and", "&", "or"]) && $0.takeMemberName() != nil }
        return memberName != nil && isAtBreak && !isForSeveral
    }

    /// "With alarm at 8pm", "alarm 20:00", "at 8 with an alarm", "remind me at 8pm".
    mutating func readAlarm() -> Bool {
        guard reminderStyle == nil else { return false }
        if let time = attemptValue({ reader -> ClockTime? in
            guard reader.take(["at"]), let time = reader.takeTime() else { return nil }
            return reader.takeRequestedAlarm() || reader.take(["alarm"]) ? time : nil
        }) {
            alarmTime = time
        } else if attempt({ $0.takeRequestedAlarm() }) {
            alarmTime = attemptValue { $0.takeAlarmTime() }
        } else {
            // "Test the alarm at noon" is a chore of its own.
            guard !isAfter(Vocabulary.beforeOtherAlarms), take(["alarm"]) || take(anyOf: Vocabulary.reminderRequests),
                  let time = takeAlarmTime()
            else { return false }
            alarmTime = time
        }
        reminderStyle = .cutoffSystemAlarm
        return true
    }

    /// "Remind me every 30 min", "no reminders", "with sticky reminders".
    mutating func readReminders() -> Bool {
        if reminderIntervalMinutes == nil, let length = attemptValue({ reader -> Int? in
            guard reader.take(anyOf: Vocabulary.reminderRequests), reader.take(["every", "each"]) else { return nil }
            return reader.take(["hour"]) ? 60 : reader.takeLength()
        }) {
            reminderIntervalMinutes = min(8 * 60, max(10, length))
            return true
        }
        guard wantsReminders == nil, reminderStyle == nil else { return false }
        if take(anyOf: Vocabulary.noReminders) {
            wantsReminders = false
        } else if take(anyOf: Vocabulary.stickyReminders) {
            reminderStyle = .stickyLiveActivity
        } else if take(anyOf: Vocabulary.gentleReminders) {
            reminderStyle = .gentlePings
        } else {
            guard take(anyOf: Vocabulary.reminderRequests), isAtBreak else { return false }
            wantsReminders = true
        }
        return true
    }
}

// MARK: - Taking words

private extension LineReader {
    var isAtEnd: Bool { position >= words.count }
    var isAtNewClause: Bool { !isAtEnd && words[position].startsClause }

    /// True when what comes next can't belong to the words just read: the end, a comma or the start of another detail.
    var isAtBreak: Bool {
        isAtEnd || isAtNewClause || words[position].isNumber || Vocabulary.openings.contains(words[position].text)
    }

    /// Whether the detail being read follows one of these words.
    func isAfter(_ options: Set<String>) -> Bool {
        phraseStart > 0 && options.contains(words[phraseStart - 1].text)
    }

    /// Reads something that spans several words, or nothing at all.
    mutating func attempt(_ read: (inout LineReader) -> Bool) -> Bool {
        let before = self
        if read(&self) { return true }
        self = before
        return false
    }

    mutating func attemptValue<Value>(_ read: (inout LineReader) -> Value?) -> Value? {
        let before = self
        if let value = read(&self) { return value }
        self = before
        return nil
    }

    mutating func takeOne(of options: Set<String>) -> String? {
        guard !isAtEnd, options.contains(words[position].text) else { return nil }
        position += 1
        return words[position - 1].text
    }

    mutating func take(_ options: Set<String>) -> Bool {
        takeOne(of: options) != nil
    }

    mutating func takeValue<Value>(from table: [String: Value]) -> Value? {
        guard !isAtEnd, let value = table[words[position].text] else { return nil }
        position += 1
        return value
    }

    /// Takes the longest of these phrases the line continues with.
    mutating func take(anyOf phrases: [String]) -> Bool {
        let rest = words[position...].map(\.text)
        let lengths = phrases.compactMap { phrase -> Int? in
            let parts = phrase.split(separator: " ")
            return parts.count <= rest.count && zip(parts, rest).allSatisfy { $0 == $1 } ? parts.count : nil
        }
        guard let longest = lengths.max() else { return false }
        position += longest
        return true
    }

    // MARK: Numbers

    mutating func takeNumber() -> Double? {
        guard !isAtEnd else { return nil }
        if words[position].isNumber {
            guard let value = Double(words[position].text.replacing(",", with: ".")), value < 1_000 else { return nil }
            position += 1
            return value
        }
        guard let value = takeValue(from: Vocabulary.numbers) else { return nil }
        guard value >= 20, !isAtEnd, let ones = Vocabulary.numbers[words[position].text], ones < 10 else { return Double(value) }
        position += 1
        return Double(value + ones)
    }

    /// The end of "10-15" and "2 or 3".
    mutating func takeRangeEnd() -> Double? {
        attemptValue { reader in
            guard !reader.isAtEnd, reader.words[reader.position].followsHyphen || reader.take(["to", "or"]) else { return nil }
            return reader.takeNumber()
        }
    }

    /// "2nd", "15th".
    mutating func takeNumericOrdinal() -> Int? {
        guard !isAtEnd, words[position].isNumber, words[position].text.last?.isLetter == true,
              let number = Int(words[position].text.prefix { $0.isNumber })
        else { return nil }
        position += 1
        return number
    }

    /// The number in "every 2 weeks", "every other week" and "every few days".
    mutating func takeCount() -> Int? {
        if let count = takeValue(from: Vocabulary.repeatOrdinals) ?? takeNumericOrdinal() { return min(365, count) }
        if take(anyOf: ["couple", "couple of"]) { return 2 }
        if take(["few"]) { return 3 }
        guard let number = takeNumber() else { return nil }
        return Int(takeRangeEnd() ?? number)
    }

    mutating func takeTimes() -> Int? {
        if let times = takeValue(from: ["once": 1, "twice": 2, "thrice": 3]) { return times }
        return attemptValue { reader in
            guard let number = reader.takeNumber(), reader.take(["times", "time", "x"]) else { return nil }
            return Int(number)
        }
    }

    mutating func takePeriod(allowsLetters: Bool = false) -> RepeatInterval? {
        if take(["morning", "mornings"]) {
            isForMornings = true
            return RepeatInterval(1, .days)
        }
        return takeValue(from: Vocabulary.periods) ?? (allowsLetters ? takeValue(from: Vocabulary.periodLetters) : nil)
    }

    mutating func takeAdverb() -> RepeatInterval? {
        guard take(["bi"]) else { return takeValue(from: Vocabulary.adverbs) }
        return takeValue(from: ["weekly": RepeatInterval(2, .weeks), "monthly": RepeatInterval(2, .months)])
    }

    mutating func takeLength() -> Int? {
        if let fixed = Vocabulary.lengths.first(where: { take(anyOf: $0.phrases) }) { return fixed.minutes }
        guard let start = takeNumber() else { return nil }
        let number = takeRangeEnd() ?? start
        if take(["h", "hr", "hrs", "hour", "hours"]) {
            let rest = attemptValue { reader -> Double? in
                let isGlued = !reader.isAtEnd && reader.words[reader.position].gap.isEmpty
                _ = reader.take(["and", "&"])
                guard let minutes = reader.takeNumber(), reader.take(Vocabulary.minuteWords) || isGlued else { return nil }
                return minutes
            }
            return max(1, Int(number * 60 + (rest ?? 0)))
        }
        guard number >= 1, take(Vocabulary.minuteWords) else { return nil }
        return Int(number)
    }

    // MARK: Days

    struct WeekdayList {
        var days: [Int]
        /// More than one day, or a plural like "Tuesdays", which can only mean every week.
        var isSeveral: Bool
        /// Written out, so "sun" and "sat" as ordinary words don't count on their own.
        var isFullName: Bool
    }

    mutating func takeWeekdays() -> WeekdayList? {
        let list = takeWeekdayWords()
        if list != nil, take(Vocabulary.partsOfDay) {
            isForMornings = words[position - 1].text.hasPrefix("morning")
        }
        return list
    }

    mutating func takeWeekdayWords() -> WeekdayList? {
        if take(anyOf: Vocabulary.workdayPlurals) {
            return WeekdayList(days: Vocabulary.workdays, isSeveral: true, isFullName: true)
        }
        if take(["weekday", "workday", "weeknight"]) {
            return WeekdayList(days: Vocabulary.workdays, isSeveral: false, isFullName: false)
        }
        // "On weekends" means both days. "Every weekend" means once, and Saturday leaves Sunday for catching up.
        if take(["weekends"]) { return WeekdayList(days: [1, 7], isSeveral: true, isFullName: true) }
        if take(["weekend"]) { return WeekdayList(days: [7], isSeveral: false, isFullName: false) }

        guard !isAtEnd else { return nil }
        let firstWord = words[position].text
        guard let start = takeWeekday() else { return nil }
        var days: Set = [start]
        if let end = attemptValue({ reader -> Int? in
            guard !reader.isAtEnd else { return nil }
            guard reader.words[reader.position].followsHyphen || reader.take(["to", "through", "thru", "until"]) else { return nil }
            return reader.takeWeekday()
        }) {
            days.formUnion((1...7).filter { start <= end ? (start...end).contains($0) : $0 >= start || $0 <= end })
        }
        while let next = attemptValue({ reader -> Int? in
            _ = reader.take(["and", "&", "+", "/", "or"])
            return reader.takeWeekday()
        }) {
            days.insert(next)
        }
        return WeekdayList(
            days: days.sorted(),
            isSeveral: days.count > 1 || firstWord.hasSuffix("days"),
            isFullName: firstWord.contains("day")
        )
    }

    mutating func takeWeekday() -> Int? {
        guard !isAtEnd else { return nil }
        let text = words[position].text
        guard let day = Vocabulary.weekdays[text.hasSuffix("days") ? String(text.dropLast()) : text] else { return nil }
        position += 1
        return day
    }

    mutating func takeDayOfMonth() -> Int? {
        if take(anyOf: ["last day"]) { return 28 }
        if let day = takeValue(from: Vocabulary.dayOrdinals) { return day }
        let day = take(["day"]) ? takeNumber().map { Int($0) } : takeNumericOrdinal()
        guard let day, (1...31).contains(day) else { return nil }
        return min(28, day)
    }

    // MARK: Times

    struct ClockTime {
        /// Minutes after midnight, read as a morning time unless "pm" or a 24-hour time says otherwise.
        var minutes: Int
        var isCertain: Bool

        /// "At 8" usually means the evening, because an alarm is for a chore that still isn't done by then.
        func minutes(isForMornings: Bool) -> Int {
            isCertain || isForMornings ? minutes : minutes + 12 * 60
        }
    }

    mutating func takeTime() -> ClockTime? {
        if take(["noon", "midday"]) { return ClockTime(minutes: 12 * 60, isCertain: true) }
        guard !isAtEnd, words[position].isNumber else { return nil }
        let text = words[position].text
        let parts = text.split { ":.,".contains($0) }.compactMap { Int($0) } + [0]
        guard parts.count > 1, parts[0] < 24, parts[1] < 60 else { return nil }
        position += 1
        _ = take(["o'clock"])

        if take(anyOf: ["am", "a m", "in the morning"]) {
            return ClockTime(minutes: parts[0] % 12 * 60 + parts[1], isCertain: true)
        }
        if take(anyOf: ["pm", "p m", "in the afternoon", "in the evening", "at night"]) {
            return ClockTime(minutes: (parts[0] % 12 + 12) * 60 + parts[1], isCertain: true)
        }
        return ClockTime(minutes: parts[0] * 60 + parts[1], isCertain: parts[0] >= 12 || text.hasPrefix("0"))
    }

    mutating func takeAlarmTime() -> ClockTime? {
        _ = take(["at", "for", "by", "around", "@"])
        return takeTime()
    }

    /// "With an alarm", "set an alarm": words that can only ask for one. A line that starts with "Set alarm" is a chore.
    mutating func takeRequestedAlarm() -> Bool {
        guard take(["with", "plus", "and", "add"]) || (phraseStart > 0 && take(["set"])) else { return false }
        _ = take(["a", "an"])
        return take(["alarm"])
    }

    // MARK: People

    /// "Sam's turn" or "my turn".
    mutating func takeTurnOwner() -> String? {
        let owner = take(["my"]) ? ownName : takeMemberName(isPossessive: true)
        return take(["turn", "job"]) && isAtBreak ? owner : nil
    }

    mutating func takeMemberName(isPossessive: Bool = false) -> String? {
        let rest = words[position...].map(\.text)
        let match = members
            .filter { member in
                guard let last = member.words.last, member.words.count <= rest.count else { return false }
                let typed = rest[member.words.count - 1]
                return member.words.dropLast().elementsEqual(rest.prefix(member.words.count - 1))
                    && (typed == last || (isPossessive && typed == last + "'s"))
            }
            .max { $0.words.count < $1.words.count }
        guard let match else { return nil }
        position += match.words.count
        return match.name
    }
}

// MARK: - Words with a meaning

private enum Vocabulary {
    static let weekdays = [
        "sunday": 1, "sun": 1, "monday": 2, "mon": 2, "tuesday": 3, "tue": 3, "tues": 3, "wednesday": 4, "wed": 4, "weds": 4,
        "thursday": 5, "thu": 5, "thur": 5, "thurs": 5, "friday": 6, "fri": 6, "saturday": 7, "sat": 7
    ]
    static let workdays = Array(2...6)
    static let workdayPlurals = ["weekdays", "workdays", "weeknights", "week days", "work days", "business days", "school days"]
    static let weekdayOpenings = ["every", "each", "every single", "on", "on the", "on every", "on each", "at", "at the", "over the"]
    static let weekOrdinals: Set = ["first", "1st", "second", "2nd", "third", "3rd", "fourth", "4th", "last"]
    static let partsOfDay: Set = ["morning", "mornings", "afternoon", "afternoons", "evening", "evenings", "night", "nights"]
    static let exceptions = ["except", "except on", "except for", "but not", "but not on", "apart from"]

    static let numbers = [
        "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10,
        "eleven": 11, "twelve": 12, "fifteen": 15, "twenty": 20, "thirty": 30, "forty": 40, "fifty": 50, "sixty": 60, "ninety": 90
    ]
    static let repeatOrdinals = ["other": 2, "second": 2, "alternate": 2, "third": 3, "fourth": 4, "fifth": 5, "sixth": 6]
    static let dayOrdinals = [
        "first": 1, "second": 2, "third": 3, "fourth": 4, "fifth": 5, "tenth": 10, "fifteenth": 15, "twentieth": 20
    ]

    static let periods: [String: RepeatInterval] = [
        "day": RepeatInterval(1, .days), "days": RepeatInterval(1, .days),
        "evening": RepeatInterval(1, .days), "night": RepeatInterval(1, .days), "nights": RepeatInterval(1, .days),
        "week": RepeatInterval(1, .weeks), "weeks": RepeatInterval(1, .weeks),
        "wk": RepeatInterval(1, .weeks), "wks": RepeatInterval(1, .weeks), "fortnight": RepeatInterval(2, .weeks),
        "month": RepeatInterval(1, .months), "months": RepeatInterval(1, .months),
        "mo": RepeatInterval(1, .months), "mos": RepeatInterval(1, .months),
        "quarter": RepeatInterval(3, .months), "season": RepeatInterval(3, .months),
        "year": RepeatInterval(12, .months), "years": RepeatInterval(12, .months),
        "yr": RepeatInterval(12, .months), "yrs": RepeatInterval(12, .months),
        "spring": RepeatInterval(12, .months), "summer": RepeatInterval(12, .months), "autumn": RepeatInterval(12, .months),
        "fall": RepeatInterval(12, .months), "winter": RepeatInterval(12, .months)
    ]
    /// Only after a number, as in "every 2w".
    static let periodLetters: [String: RepeatInterval] = [
        "d": RepeatInterval(1, .days), "w": RepeatInterval(1, .weeks), "m": RepeatInterval(1, .months), "y": RepeatInterval(12, .months)
    ]
    static let adverbs: [String: RepeatInterval] = [
        "daily": RepeatInterval(1, .days), "everyday": RepeatInterval(1, .days), "nightly": RepeatInterval(1, .days),
        "weekly": RepeatInterval(1, .weeks), "biweekly": RepeatInterval(2, .weeks), "fortnightly": RepeatInterval(2, .weeks),
        "monthly": RepeatInterval(1, .months), "bimonthly": RepeatInterval(2, .months), "quarterly": RepeatInterval(3, .months),
        "yearly": RepeatInterval(12, .months), "annually": RepeatInterval(12, .months)
    ]
    static let ofTheMonth = [
        "of the month", "of each month", "of every month", "of a month", "day of the month", "day of each month",
        "day of every month", "each month", "every month"
    ]
    static let whenever = [
        "whenever", "whenever i can", "whenever you can", "whenever we can", "whenever possible", "whenever i have time",
        "when able", "when i can", "when you can", "when we can", "when possible", "when i have time", "when there's time",
        "if i have time", "if there's time", "any time", "anytime", "sometime", "someday", "no rush",
        "now and then", "every now and then", "once in a while", "every once in a while", "from time to time", "occasionally"
    ]

    static let firstDueOpenings = [
        "starting", "starting on", "starting from", "starts", "starts on", "start", "beginning", "from", "due", "due on"
    ]
    static let justDone = [
        "i just did it", "just did it", "i just did this", "just did this", "just did that", "i did it today", "did it today",
        "i already did it", "already did it", "just done", "done today", "already done", "did it already", "just finished"
    ]
    /// "Pack for tomorrow" and "Prep for Monday" are about the day, not due on it.
    static let beforeOneTimeDays: Set = [
        "for", "until", "till", "of", "since", "before", "after", "by", "last", "next", "this", "happy", "than"
    ]

    static let minuteWords: Set = ["m", "min", "mins", "minute", "minutes"]
    static let lengths: [(phrases: [String], minutes: Int)] = [
        (["an hour and a half", "hour and a half", "one and a half hours", "1 and a half hours"], 90),
        (["an hour"], 60),
        (["three quarters of an hour"], 45),
        (["half an hour", "half hour", "a half hour"], 30),
        (["quarter of an hour", "a quarter of an hour", "quarter hour"], 15),
        (["a few minutes", "few minutes"], 5),
        (["a couple of minutes", "a couple minutes", "couple of minutes"], 2)
    ]
    static let lengthOpenings = [
        "for", "for about", "about", "around", "roughly", "approximately", "approx", "takes", "take", "it takes", "only", "just",
        "max", "under", "in under", "less than", "in less than", "up to"
    ]
    /// "Every 30 min", "in 10 min" and "after 5 min" say when, not how long.
    static let beforeOtherLengths: Set = [
        "every", "each", "in", "after", "within", "per", "at", "about", "around", "under", "than", "to"
    ]

    static let takeTurns = [
        "take turns", "taking turns", "we take turns", "and take turns", "in turns", "by turns", "alternate", "and alternate", "alternating"
    ]
    static let reminderRequests = [
        "remind me", "and remind me", "nudge me", "with a reminder", "with reminder", "with reminders", "reminder", "reminders"
    ]
    static let noReminders = [
        "no reminder", "no reminders", "without a reminder", "without reminder", "without reminders", "with no reminders",
        "don't remind me", "dont remind me", "do not remind me", "no notifications", "without notifications"
    ]
    static let stickyReminders = [
        "sticky reminder", "sticky reminders", "with a sticky reminder", "with sticky reminders", "with sticky reminder",
        "on the lock screen", "on my lock screen", "keep it on the lock screen", "keep it on my lock screen"
    ]
    static let gentleReminders = [
        "gentle reminder", "gentle reminders", "with a gentle reminder", "with gentle reminders", "with gentle reminder"
    ]
    static let beforeOtherAlarms: Set = ["a", "an", "the", "my", "set", "check", "test", "turn", "smoke", "fire", "car", "and"]

    static let leadIns = [
        "remind me to", "remember to", "don't forget to", "dont forget to", "do not forget to", "i need to", "i have to", "i want to",
        "i should", "we need to", "we have to", "we should", "need to", "have to", "please"
    ]
    /// Words that start another detail, so the one before them is complete.
    static let openings: Set = [
        "and", "&", "+", "@", "every", "each", "on", "for", "with", "without", "at", "about", "around", "by", "from", "starting", "starts",
        "due", "once", "twice", "daily", "weekly", "monthly", "yearly", "alarm", "remind", "reminder", "reminders", "no", "takes", "take",
        "today", "tonight", "tomorrow", "this", "next", "just", "whenever", "when", "if", "half", "an"
    ]
}

// MARK: - What a chore is about

/// What a chore's name says about it: where it happens, an icon, and the catalog chore it resembles.
private struct ChoreTopic {
    private(set) var draft = QuickAddDraft()

    init(name: String, templates: [StarterChoreTemplate]) {
        let words = Set(ChoreWords.all(in: name))
        let place = Self.places.first { !words.isDisjoint(with: $0.words) }?.room
        let thing = Self.things.first { !words.isDisjoint(with: $0.words) }

        if let same = Self.sameChore(as: name, in: place, from: templates) {
            draft = QuickAddDraft(template: same)
            draft.iconSymbol = thing?.icon ?? same.iconSymbol
            // The catalog's day is only an example, and nobody should be surprised by an alarm they didn't ask for.
            if draft.scheduleMode == .fixedCalendar { draft.take([.schedule], from: QuickAddDraft()) }
            if draft.reminderStyle == .cutoffSystemAlarm { draft.reminderStyle = .stickyLiveActivity }
            draft.stated = []
        } else {
            draft = QuickAddDraft(room: place ?? thing?.room ?? .general)
            draft.iconSymbol = thing?.icon ?? draft.iconSymbol
            if let similar = Self.similarChore(to: name, from: templates) {
                draft.estimatedMinutes = similar.estimatedMinutes
                draft.energyLevel = similar.energyLevel
            }
        }
        if place != nil { draft.stated.insert(.room) }
    }

    /// The catalog chore that covers everything distinctive in the name. A looser match would add a first step that
    /// doesn't fit: "Pay the water bill" shouldn't start with filling a watering can.
    private static func sameChore(
        as name: String,
        in place: RoomCategory?,
        from templates: [StarterChoreTemplate]
    ) -> StarterChoreTemplate? {
        let typed = ChoreWords.distinctive(in: name)
        guard !typed.isEmpty else { return nil }
        let isCleaning = ChoreWords.isCleaning(name)
        let candidates = templates.compactMap { template -> (template: StarterChoreTemplate, share: Double)? in
            guard place == nil || place == template.room else { return nil }
            let all = ChoreWords.distinctive(in: template.title)
            // Cleaning the windows isn't opening them.
            guard typed.isSubset(of: all), !isCleaning || ChoreWords.isCleaning(template.title) else { return nil }
            guard !typed.isDisjoint(with: ChoreWords.mainTopic(of: template.title)) else { return nil }
            return (template, Double(typed.count) / Double(all.count) + (template.recommendedByDefault ? 1 : 0))
        }
        let best = candidates.map(\.share).max()
        return candidates.first { $0.share == best }?.template
    }

    /// A catalog chore done with the same tool, which takes about as long: "Vacuum the stairs" and "Vacuum floors".
    private static func similarChore(to name: String, from templates: [StarterChoreTemplate]) -> StarterChoreTemplate? {
        let activities = ChoreWords.distinctive(in: name).intersection(ChoreWords.activities)
        return templates.first { !ChoreWords.distinctive(in: $0.title).isDisjoint(with: activities) }
    }

    /// Names of places say where a chore is more reliably than the things in it.
    private static let places: [(words: Set<String>, room: RoomCategory)] = [
        (["kitchen", "pantry"], .kitchen),
        (["bathroom", "restroom", "washroom", "ensuite"], .bathroom),
        (["bedroom", "nursery"], .bedroom),
        (["living", "lounge", "den", "office", "playroom", "dining"], .living),
        (["laundryroom"], .laundry),
        (["entryway", "entry", "hallway", "hall", "foyer", "porch", "mudroom"], .entryAndTrash),
        (["garden", "yard", "lawn", "balcony", "patio"], .petsAndPlants),
        (["garage", "basement", "attic", "car"], .general)
    ]

    /// The first match wins, so words that belong to one room only come before ambiguous ones like "sink".
    private static let things: [(words: Set<String>, icon: String, room: RoomCategory)] = [
        (["litter"], "tray.full.fill", .petsAndPlants),
        (["dog", "puppy"], "dog.fill", .petsAndPlants),
        (["cat", "kitten"], "cat.fill", .petsAndPlants),
        (["fish", "aquarium"], "fish.fill", .petsAndPlants),
        (["bird"], "bird.fill", .petsAndPlants),
        (["pet", "hamster", "rabbit"], "pawprint.fill", .petsAndPlants),
        (["plant", "flower", "herb"], "leaf.fill", .petsAndPlants),
        (["garden", "lawn", "yard", "leaf", "weed", "mow"], "tree.fill", .petsAndPlants),
        (["fold", "iron", "ironing", "sock", "shirt"], "tshirt.fill", .laundry),
        (["laundry", "washer", "hamper", "clothes"], "washer.fill", .laundry),
        (["dryer", "lint"], "dryer.fill", .laundry),
        (["toilet"], "toilet.fill", .bathroom),
        (["shower"], "shower.fill", .bathroom),
        (["bath", "bathtub", "tub"], "bathtub.fill", .bathroom),
        (["mirror", "towel", "toothbrush", "tooth"], "shower.fill", .bathroom),
        (["bed", "sheet", "pillow", "pillowcase", "duvet", "mattress", "nightstand"], "bed.double.fill", .bedroom),
        (["closet", "wardrobe"], "hanger", .bedroom),
        (["trash", "recycling", "recyclable", "compost"], "trash.fill", .entryAndTrash),
        (["bin", "curb"], "arrow.up.bin.fill", .entryAndTrash),
        (["mail", "letter", "package", "parcel"], "envelope.open.fill", .entryAndTrash),
        (["shoe", "coat"], "hanger", .entryAndTrash),
        (["vacuum", "carpet", "rug"], "fanblades.fill", .living),
        (["mop", "floor"], "drop.triangle.fill", .living),
        (["sofa", "toy", "table", "tv", "remote"], "sofa.fill", .living),
        (["desk", "computer"], "desktopcomputer", .living),
        (["dust", "shelf", "sweep", "stair", "blind", "curtain"], "sparkles", .living),
        (["fridge", "freezer"], "refrigerator.fill", .kitchen),
        (["coffee", "kettle"], "cup.and.saucer.fill", .kitchen),
        (["bottle"], "waterbottle.fill", .kitchen),
        (["grocery", "shopping"], "cart.fill", .kitchen),
        (["pan", "pot", "stove", "oven", "cook", "dinner", "lunch", "meal"], "frying.pan.fill", .kitchen),
        (["sink"], "sink.fill", .kitchen),
        (["dish", "dishwasher"], "dishwasher.fill", .kitchen),
        (["counter", "microwave", "toaster", "cupboard"], "fork.knife", .kitchen),
        (["pill", "vitamin", "medication", "medicine"], "pills.fill", .general),
        (["bill", "rent", "tax", "budget", "insurance", "invoice"], "creditcard.fill", .general),
        (["car"], "car.fill", .general),
        (["bike", "bicycle"], "bicycle", .general),
        (["bag", "backpack"], "backpack.fill", .general),
        (["read", "library"], "book.fill", .general),
        (["workout", "exercise", "gym"], "dumbbell.fill", .general)
    ]
}

/// Compares chore names word by word, so "Do the dishes" and "dish" meet, and "cat" never matches "catch".
private enum ChoreWords {
    static let articles: Set = ["the", "a", "an", "my", "our", "your"]
    /// One of these is enough to borrow the time from another chore done the same way.
    static let activities: Set = ["vacuum", "mop", "dust", "sweep", "fold", "iron"]

    /// Words that say little about which chore it is.
    private static let fillers: Set = articles.union([
        "and", "or", "of", "to", "in", "on", "at", "up", "out", "off", "away", "with", "for", "from", "all", "some", "it", "down",
        "main", "quick", "old", "new", "whole", "home", "house", "room", "reusable", "area", "surface", "minute", "every", "each", "do"
    ])
    /// Verbs people use interchangeably for the same chore.
    private static let looseVerbs: Set = ["clean", "tidy", "clear", "wipe", "scrub", "reset", "organize", "deep"]
    private static let cleaningVerbs = looseVerbs.union(["wash", "vacuum", "mop", "dust", "sweep", "scoop", "brush", "descale", "rinse"])
    private static let placeNames: Set = [
        "kitchen", "bathroom", "bedroom", "living", "laundryroom", "entryway", "hallway", "office", "dining"
    ]
    private static let synonyms = [
        "hoover": "vacuum", "vacuuming": "vacuum", "mopping": "mop", "dusting": "dust", "folding": "fold", "garbage": "trash",
        "rubbish": "trash", "recycle": "recycling", "houseplant": "plant", "bedsheet": "sheet", "bedding": "sheet",
        "refrigerator": "fridge", "countertop": "counter", "worktop": "counter", "stovetop": "stove", "hob": "stove", "cooktop": "stove",
        "couch": "sofa", "television": "tv", "loo": "toilet", "teeth": "tooth", "med": "medication", "shelve": "shelf", "leave": "leaf"
    ]

    static func all(in text: String) -> [String] {
        text.foldedForComparison
            .replacing("laundry room", with: "laundryroom")
            .split { !$0.isLetter && $0 != "'" }
            .map { word in
                let singular = singular(of: String(word))
                return synonyms[singular] ?? singular
            }
    }

    static func distinctive(in text: String) -> Set<String> {
        Set(all(in: text)).subtracting(fillers).subtracting(looseVerbs).subtracting(placeNames)
    }

    /// In "Sort mail & tidy shoes", the mail is what the rest of the template describes. "Wash" in "Wash & fold laundry"
    /// isn't a chore yet, so there it takes the whole name.
    static func mainTopic(of title: String) -> Set<String> {
        let start = title.replacing(" and ", with: "&").split { "&,".contains($0) }.first.map(String.init) ?? title
        return all(in: start).filter { !fillers.contains($0) }.count > 1 ? distinctive(in: start) : distinctive(in: title)
    }

    static func isCleaning(_ text: String) -> Bool {
        !cleaningVerbs.isDisjoint(with: all(in: text))
    }

    /// What to look for in the catalog. "Clean" only counts while it's the only word.
    static func searchTerms(in text: String) -> [String] {
        let words = all(in: text).filter { !fillers.contains($0) }
        let telling = words.filter { !looseVerbs.contains($0) }
        return telling.isEmpty ? words : telling
    }

    private static func singular(of word: String) -> String {
        if word.count > 4, word.hasSuffix("ies") { return word.dropLast(3) + "y" }
        if ["sses", "shes", "ches", "xes"].contains(where: word.hasSuffix) { return String(word.dropLast(2)) }
        let isPlural = word.count > 3 && word.hasSuffix("s") && !["ss", "us", "is"].contains(where: word.hasSuffix)
        return isPlural && word != "clothes" ? String(word.dropLast()) : word
    }
}

// MARK: - Text

private extension String {
    var foldedForComparison: String {
        folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).replacing("’", with: "'")
    }

    /// Leaves names like "iPhone" alone.
    var capitalizingFirstLetter: String {
        dropFirst().first?.isUppercase == true ? self : prefix(1).uppercased() + dropFirst()
    }

    /// Whether the text is this name, or continues after it with something else.
    func startsWithName(_ name: String) -> Bool {
        guard !name.isEmpty, lowercased().hasPrefix(name.lowercased()) else { return false }
        return dropFirst(name.count).first.map { !$0.isLetter && !$0.isNumber } ?? true
    }

    /// What's left without the given parts, with loose commas and joining words at the seams tidied up.
    func removing(_ ranges: [Range<String.Index>]) -> String {
        let starts = [startIndex] + ranges.map(\.upperBound)
        let ends = ranges.map(\.lowerBound) + [endIndex]
        let pieces = zip(starts, ends).enumerated().map { index, bounds in
            var piece = String(self[bounds.0..<bounds.1])
            if index > 0 { piece.trimPrefix(#/[\s,;:.·|)\]–—\-]+/#) }
            return index < ranges.count ? piece.replacing(#/[\s,;:.·|(\[–—\-]+$/#, with: "") : piece
        }

        var name = pieces.filter { !$0.isEmpty }.joined(separator: " ").replacing(#/\s+/#, with: " ")
        name.trimPrefix(#/[\s,;·•*\-]+/#)
        if pieces[0].isEmpty { name.trimPrefix(#/(?:(?:and|then|to)\s+)+/#.ignoresCase()) }
        return name.replacing(#/(?:[\s,;·&+\-]|\b(?:and|with|for|at|every|each)\b)+$/#.ignoresCase(), with: "")
    }
}

private extension [String] {
    func containsPrefix(_ prefix: String) -> Bool {
        contains { $0.hasPrefix(prefix) }
    }
}
