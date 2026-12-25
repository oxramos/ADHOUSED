import ADHOUSEDCore
import SwiftUI

/// Where the chore's clock starts: the last time it was done or, if it never was, the day it first comes up.
struct EditorLastDone: View {
    @Binding var start: ChoreDraft.Start
    let mode: ScheduleMode
    /// "Next due tomorrow, then every 3 days."
    let outlook: String
    let home: HouseholdSnapshot
    @Environment(\.calendar) private var calendar

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            DayQuestion(
                question: "When was it last done?",
                none: "Not yet",
                days: [("Today", home.now), ("Yesterday", day(-1))],
                otherDay: day(-2),
                range: .distantPast...home.now,
                selection: lastDone
            )
            // Otherwise the set days, or the last time it was done, already say when it comes up.
            if start.lastDone == nil, mode != .fixedCalendar {
                DayQuestion(
                    question: "When does it first come up?",
                    none: "Right away",
                    days: [("Tomorrow", startOfDay(1))],
                    otherDay: startOfDay(2),
                    range: startOfDay(1)...Date.distantFuture,
                    selection: $start.firstDue
                )
                .transition(.opacity)
            }
            OutlookLine(outlook: outlook)
        }
        .padding(.horizontal, 16)
    }

    private var lastDone: Binding<Date?> {
        Binding {
            start.lastDone
        } set: { date in
            start.lastDone = date
            // Putting the day right doesn't change who did it.
            start.lastDoneBy = date == nil ? nil : (start.lastDoneBy ?? home.activeMember?.id)
        }
    }

    private func day(_ offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset, to: home.now) ?? home.now
    }

    private func startOfDay(_ offset: Int) -> Date {
        calendar.startOfDay(for: day(offset))
    }
}

/// A question about a day, with the usual answers as chips and a calendar for all others.
private struct DayQuestion: View {
    let question: String
    /// The answer that isn't a day.
    let none: String
    let days: [(title: String, date: Date)]
    /// Where the calendar opens.
    let otherDay: Date
    let range: ClosedRange<Date>
    @Binding var selection: Date?
    /// Keeps the calendar in place when the day picked in it happens to be one of the chips.
    @State private var showsCalendar = false
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.calendar) private var calendar

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(question)
                .themeFont(.captionStrong, in: theme)
                .foregroundStyle(theme.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            ChoiceFlow {
                ChoiceChip(none, isChosen: selection == nil) { choose(nil) }
                ForEach(days, id: \.title) { day in
                    ChoiceChip(day.title, isChosen: !isOther && isSelected(day.date)) { choose(day.date) }
                }
                ChoiceChip("Another day", isChosen: isOther) {
                    if !isOther { selection = otherDay }
                    showsCalendar = true
                }
            }
            if isOther {
                DatePicker(question, selection: calendarDay, in: range, displayedComponents: .date)
                    .labelsHidden()
                    .frame(minHeight: 44)
                    .transition(.opacity)
            }
        }
    }

    private var isOther: Bool {
        selection != nil && (showsCalendar || !days.contains { isSelected($0.date) })
    }

    private var calendarDay: Binding<Date> {
        Binding { selection ?? otherDay } set: { selection = $0 }
    }

    private func isSelected(_ date: Date) -> Bool {
        selection.map { calendar.isDate($0, inSameDayAs: date) } ?? false
    }

    /// Choosing the day it already has keeps the exact time.
    private func choose(_ date: Date?) {
        showsCalendar = false
        if let date, isSelected(date) { return }
        selection = date
    }
}
