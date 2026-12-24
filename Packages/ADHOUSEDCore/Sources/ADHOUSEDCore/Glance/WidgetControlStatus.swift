import Foundation
import SwiftUI

/// What the controls in Control Center, on the Lock Screen and on the Action button show.
public struct WidgetControlStatus: Sendable {
    /// The chore of the running timer.
    public let timerChore: String?
    /// The chore to do next.
    public let upNext: String?
    /// When paused reminders start again: "at 6:00 PM" or "tomorrow". `nil` while reminders are on.
    public let remindersReturn: String?
    public let tint: Color

    /// For the gallery, where a placeholder stands in for the name of a chore.
    public static var preview: WidgetControlStatus {
        WidgetControlStatus(
            timerChore: nil,
            upNext: "Next chore",
            remindersReturn: nil,
            tint: WidgetLook.current.controlTint
        )
    }

    /// Reads the home. Throws when the database can't be opened, for example before the first unlock after a restart.
    @MainActor
    public static func current(now: Date = .now) throws -> WidgetControlStatus {
        let home = try HomeRecords(in: IntentHome.reader())
        return WidgetControlStatus(
            timerChore: FocusTimerController.shared.session?.taskTitle,
            upNext: home.afterBreaks(at: now) { ChoresForToday(in: home, now: now).upNext?.title },
            remindersReturn: home.remindersReturn(at: now).map { ChorePhrase.moment($0, now: now) },
            tint: WidgetLook.current.controlTint
        )
    }
}
