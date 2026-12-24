import ADHOUSEDCore
import Foundation
import SwiftData

/// Planning, changing and ending breaks. Every one of them can be undone.
extension AppSession {
    /// Starts or plans a break, or saves changes to one.
    func saveBreak(_ window: VacationBreakWindow, in context: ModelContext, now: Date = .now) {
        let plan = BreakPlan(window, among: ADHOUSEDPreferences.shared.activeOrUpcomingVacationBreaks(at: now))
        let isChange = plan.replaced.contains { $0.id == window.id }
        attempt {
            try swapBreaks(plan.replaced, for: [plan.window], in: context)
            HapticsEngine.shared.playMechanicalTap()
            offerUndo(
                isChange ? "Break changed" : confirmation(for: plan.window, now: now),
                systemImage: plan.window.iconSymbol
            ) {
                self.attempt { try self.swapBreaks([plan.window], for: plan.replaced, in: context) }
            }
        }
    }

    func removeBreak(_ window: VacationBreakWindow, in context: ModelContext) {
        attempt {
            try swapBreaks([window], for: [], in: context)
            HapticsEngine.shared.playMechanicalTap()
            offerUndo("\(window.title) removed", systemImage: "calendar.badge.minus") {
                self.attempt { try self.swapBreaks([], for: [window], in: context) }
            }
        }
    }

    /// Ends the break that's on. Chores that waited carry on from where they were.
    func endBreak(home: HouseholdSnapshot, in context: ModelContext, now: Date = .now) {
        let ended = ADHOUSEDPreferences.shared.vacationBreaks.filter { $0.isActive(at: now) }
        let before = home.chores.map { item in
            (
                chore: item.chore,
                anchor: item.chore.freshnessAnchorDate,
                schedule: TaskActionService.ScheduleSnapshot(of: item.chore)
            )
        }
        attempt {
            try TaskActionService.endActiveVacationBreakEarly(in: context, now: now)
            HapticsEngine.shared.playMechanicalTap()
            offerUndo("Break ended", systemImage: "bell.fill") {
                self.attempt {
                    for item in before where item.chore.stillExists && item.chore.freshnessAnchorDate != item.anchor {
                        try TaskActionService.restoreSchedule(item.schedule, in: context)
                    }
                    try self.swapBreaks([], for: ended, in: context)
                }
            }
        }
    }

    /// Turns reminders back on after "pause everything" from a notification or Siri.
    func resumeReminders(pausedUntil: Date, in context: ModelContext) {
        attempt {
            try TaskActionService.clearAwayPause(in: context)
            HapticsEngine.shared.playMechanicalTap()
            offerUndo("Reminders are on", systemImage: "bell.fill") {
                self.attempt {
                    try TaskActionService.pauseReminders(
                        scope: .entireHousehold,
                        durationMinutes: Int((pausedUntil.timeIntervalSinceNow / 60).rounded(.up)),
                        in: context
                    )
                }
            }
        }
    }

    /// Removes some breaks and adds others without changing how fresh any chore is.
    private func swapBreaks(
        _ old: [VacationBreakWindow],
        for new: [VacationBreakWindow],
        in context: ModelContext
    ) throws {
        for window in old {
            // Removing a break that's on makes up for the days chores waited. Nobody came back here, so that is
            // switched off first.
            var withoutCatchingUp = window
            withoutCatchingUp.freezeChoreDecay = false
            try TaskActionService.scheduleVacationBreak(withoutCatchingUp, in: context)
            try TaskActionService.removeVacationBreak(id: window.id, in: context)
        }
        for window in new {
            try TaskActionService.scheduleVacationBreak(window, in: context)
        }
    }

    private func confirmation(for window: VacationBreakWindow, now: Date) -> String {
        window.isActive(at: now)
            ? "On a break until \(BreakPhrase.moment(window.endDate, now: now))"
            : "\(window.title) planned"
    }
}
