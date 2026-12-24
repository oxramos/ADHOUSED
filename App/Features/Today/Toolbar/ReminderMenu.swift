import ADHOUSEDCore
import SwiftData
import SwiftUI

/// Peace and quiet for a while, and back to normal.
struct ReminderMenu: View {
    let home: HouseholdSnapshot
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSession.self) private var session

    var body: some View {
        let now = home.now
        let activeBreak = preferences.activeVacationBreak(at: now)
        let pausedUntil = home.household?.awayPauseUntil.flatMap { $0 > now ? $0 : nil }
        let isQuiet = activeBreak != nil || pausedUntil != nil

        Menu {
            if let activeBreak {
                Section("On a break \(BreakPhrase.range(of: activeBreak, now: now).midSentence)") {
                    Button("End break", systemImage: "play.circle") {
                        session.endBreak(home: home, in: modelContext)
                    }
                }
            } else if let pausedUntil {
                Section("Paused until \(BreakPhrase.moment(pausedUntil, now: now))") {
                    Button("Resume reminders", systemImage: "bell") {
                        session.resumeReminders(pausedUntil: pausedUntil, in: modelContext)
                    }
                }
            } else {
                Section(preferences.sharesHome ? "Pause everyone's reminders" : "Pause reminders") {
                    ForEach(ReminderPause.allCases, id: \.self) { pause in
                        pauseButton(pause, now: now)
                    }
                }
            }
            Button("Plan a break", systemImage: "calendar.badge.clock") { session.present(.breaks) }
        } label: {
            Label("Reminders", systemImage: isQuiet ? "bell.slash.fill" : "bell")
                .contentTransition(.symbolEffect(.replace))
        }
        .accessibilityValue(isQuiet ? "Paused" : "On")
    }

    private func pauseButton(_ pause: ReminderPause, now: Date) -> some View {
        let dayStart = home.household?.awakeStartMinutes ?? 8 * 60 + 30
        return Button {
            session.pauseReminders(until: pause.end(from: .now, dayStart: dayStart), in: modelContext)
        } label: {
            Text(pause.title)
            Text("Until \(BreakPhrase.moment(pause.end(from: now, dayStart: dayStart), now: now))")
        }
    }
}

/// How long reminders can stay quiet with one tap.
private enum ReminderPause: CaseIterable {
    case oneHour, threeHours, restOfToday

    var title: String {
        switch self {
        case .oneHour: "For 1 hour"
        case .threeHours: "For 3 hours"
        case .restOfToday: "For the rest of today"
        }
    }

    /// - Parameter dayStart: When the day begins in this home, in minutes after midnight.
    func end(from date: Date, dayStart: Int) -> Date {
        switch self {
        case .oneHour: date.addingTimeInterval(3_600)
        case .threeHours: date.addingTimeInterval(3 * 3_600)
        case .restOfToday: VacationBreakPreset.restOfToday.suggestedRange(from: date, awakeStartMinutes: dayStart).end
        }
    }
}
