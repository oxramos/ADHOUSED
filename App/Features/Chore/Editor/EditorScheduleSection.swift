import ADHOUSEDCore
import SwiftUI

/// When the chore comes around: three ways to put it, the details of the chosen one, and what that comes down to.
struct EditorScheduleSection: View {
    @Binding var schedule: ChoreDraft.Schedule
    /// "Next due tomorrow, then every 3 days."
    let outlook: String
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeading("How often")
            SettingsCard {
                ForEach(ScheduleMode.allCases) { mode in
                    VStack(alignment: .leading, spacing: 0) {
                        EditorChoiceRow(
                            title: mode.title,
                            explanation: mode.subtitle,
                            isChosen: schedule.mode == mode
                        ) {
                            schedule.mode = mode
                        }
                        if schedule.mode == mode {
                            details(of: mode)
                                .padding(.bottom, 14)
                                .transition(.opacity)
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }
            OutlookLine(outlook: outlook)
                .padding(.horizontal, 16)
                .padding(.top, 4)
        }
    }

    @ViewBuilder
    private func details(of mode: ScheduleMode) -> some View {
        switch mode {
        case .rollingFromLastDone, .flexibleWhenAble:
            EditorIntervalPicker(interval: $schedule.interval)
        case .fixedCalendar:
            setDays
        }
    }

    // MARK: Set days

    private var setDays: some View {
        VStack(alignment: .leading, spacing: 12) {
            ChoiceFlow {
                ChoiceChip("Days of the week", isChosen: schedule.rule == .weeklyDays) { schedule.rule = .weeklyDays }
                ChoiceChip("Day of the month", isChosen: schedule.rule == .monthlyDay) { schedule.rule = .monthlyDay }
            }
            switch schedule.rule {
            case .weeklyDays:
                SetDaysPicker(days: $schedule.weekdayList)
            case .monthlyDay:
                dayOfMonth
            }
        }
    }

    private var dayOfMonth: some View {
        VStack(alignment: .leading, spacing: 4) {
            Menu {
                Picker("Day of the month", selection: $schedule.dayOfMonth) {
                    ForEach(1...28, id: \.self) { day in
                        Text("Day \(day)").tag(day)
                    }
                }
                .pickerStyle(.inline)
            } label: {
                Chip("Day \(schedule.dayOfMonth)", showsMenuIndicator: true)
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .accessibilityLabel("Day of the month")
            .accessibilityValue("\(schedule.dayOfMonth)")
            Text("Up to 28, because every month has that many days.")
                .themeFont(.caption, in: theme)
                .foregroundStyle(theme.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private extension ChoreDraft.Schedule {
    /// The set days in the form their picker takes.
    var weekdayList: [Int] {
        get { weekdays.sorted() }
        set { weekdays = Set(newValue) }
    }
}
