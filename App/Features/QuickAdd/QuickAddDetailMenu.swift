import ADHOUSEDCore
import SwiftUI

/// The choices for one detail of the chore being typed.
struct QuickAddDetailMenu: View {
    let detail: QuickAddDraft.Detail
    @Binding var entry: QuickAddEntry
    let home: HouseholdSnapshot
    @Environment(\.calendar) private var calendar

    var body: some View {
        switch detail {
        case .schedule: rhythms
        case .duration: durations
        case .room: rooms
        case .person: people
        case .reminder: reminders
        case .firstDue: firstDays
        }
    }

    // MARK: How often

    @ViewBuilder
    private var rhythms: some View {
        let rhythm = choice(.schedule, RhythmChoice.init) { $1.apply(to: &$0) }
        let interval = rhythm.wrappedValue.interval ?? ChoreInterval(count: 1, unit: .weeks)
        let common = ChoreInterval.common.map(RhythmChoice.every)
        let whenever = RhythmChoice.whenever(interval)
        let setDays = Self.week(startingOn: calendar.firstWeekday).map { RhythmChoice.weekdays([$0]) }
            + [.weekdays([2, 3, 4, 5, 6]), .weekdays([1, 7])]

        // Something more particular that was typed stays on top, so the check mark always has a place.
        if !(common + setDays + [whenever]).contains(rhythm.wrappedValue) {
            MenuChoice(rhythm.wrappedValue.title, value: rhythm.wrappedValue, selection: rhythm)
            Divider()
        }
        ForEach(common, id: \.self) { MenuChoice($0.title, value: $0, selection: rhythm) }
        Divider()
        Menu("On set days") {
            ForEach(setDays, id: \.self) { MenuChoice(name(of: $0), value: $0, selection: rhythm) }
        }
        MenuChoice(
            "Whenever you can",
            explanation: "\(interval.title), without a deadline",
            value: whenever,
            selection: rhythm
        )
    }

    private func name(of rhythm: RhythmChoice) -> String {
        guard case .weekdays(let days) = rhythm else { return rhythm.title }
        return switch days {
        case [1, 7]: "Every weekend"
        case [2, 3, 4, 5, 6]: "Every weekday"
        default: "Every " + days.map { calendar.weekdaySymbols[$0 - 1] }.formatted(.list(type: .and))
        }
    }

    private static func week(startingOn first: Int) -> [Int] {
        (0..<7).map { (first - 1 + $0) % 7 + 1 }
    }

    // MARK: How long and where

    private var durations: some View {
        let minutes = choice(.duration, \.estimatedMinutes) { draft, minutes in
            draft.estimatedMinutes = minutes
            draft.energyLevel = QuickAddParser.energyLevel(forMinutes: minutes)
        }
        let offered = Set([2, 5, 10, 15, 20, 30, 45, 60, minutes.wrappedValue]).sorted()
        return ForEach(offered, id: \.self) { length in
            MenuChoice(FocusTimerFormat.minutes(length), value: length, selection: minutes)
        }
    }

    private var rooms: some View {
        let room = choice(.room, \.room) { $0.take([.room], from: QuickAddDraft(room: $1)) }
        return ForEach(RoomCategory.allCases) {
            MenuChoice($0.title, systemImage: $0.symbolName, value: $0, selection: room)
        }
    }

    // MARK: Who

    @ViewBuilder
    private var people: some View {
        let owner = choice(.person, OwnerChoice.init) { $1.apply(to: &$0) }
        MenuChoice(
            AssignmentMode.anyone.title,
            explanation: AssignmentMode.anyone.subtitle,
            value: .anyone,
            selection: owner
        )
        MenuChoice(
            AssignmentMode.alternating.title,
            explanation: AssignmentMode.alternating.subtitle,
            value: .takeTurns,
            selection: owner
        )
        Divider()
        ForEach(home.members) { person in
            MenuChoice("\(person.emoji) \(person.displayName)", value: .person(person.displayName), selection: owner)
        }
    }

    // MARK: Reminders

    @ViewBuilder
    private var reminders: some View {
        let reminder = choice(.reminder, ReminderChoice.init) { $1.apply(to: &$0) }
        MenuChoice(.gentlePings, value: .gentle, selection: reminder)
        MenuChoice(.stickyLiveActivity, value: .sticky, selection: reminder)
        Menu(ReminderIntensityTier.cutoffSystemAlarm.title, systemImage: ReminderIntensityTier.cutoffSystemAlarm.symbolName) {
            Section("If it still isn't done at") {
                ForEach(alarmTimes, id: \.self) { minutes in
                    MenuChoice(TimeOfDay.text(minutes), value: .alarm(minutes), selection: reminder)
                }
            }
        }
        Divider()
        MenuChoice("No reminders", systemImage: "bell.slash", value: .off, selection: reminder)
    }

    /// Minutes after midnight.
    private var alarmTimes: [Int] {
        Set([8, 12, 17, 18, 20, 21].map { $0 * 60 } + [entry.draft.alarmMinutes]).sorted()
    }

    // MARK: The first time

    @ViewBuilder
    private var firstDays: some View {
        let firstDue = choice(.firstDue, \.firstDue) { $0.firstDue = $1 }
        MenuChoice("Today", value: .today, selection: firstDue)
        MenuChoice("Tomorrow", value: .tomorrow, selection: firstDue)
        if !calendar.isDateInWeekend(home.now) {
            MenuChoice("This weekend", value: .thisWeekend, selection: firstDue)
        }
        if case .weekday(let day) = firstDue.wrappedValue {
            MenuChoice(calendar.weekdaySymbols[day - 1], value: .weekday(day), selection: firstDue)
        }
        Divider()
        MenuChoice("I just did it", systemImage: "checkmark", value: .justDone, selection: firstDue)
    }

    // MARK: -

    /// A detail as a single value. Setting it counts as picked by hand.
    private func choice<Value>(
        _ detail: QuickAddDraft.Detail,
        _ value: @escaping (QuickAddDraft) -> Value,
        _ change: @escaping (inout QuickAddDraft, Value) -> Void
    ) -> Binding<Value> {
        Binding {
            value(entry.draft)
        } set: { newValue in
            entry.pick(detail) { change(&$0, newValue) }
        }
    }
}

private extension MenuChoice where Value == ReminderChoice {
    init(_ style: ReminderIntensityTier, value: ReminderChoice, selection: Binding<ReminderChoice>) {
        self.init(
            style.title,
            explanation: style.explanation,
            systemImage: style.symbolName,
            value: value,
            selection: selection
        )
    }
}
