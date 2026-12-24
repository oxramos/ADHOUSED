import Foundation

/// Identifiers stored with notifications. Reminders already on someone's Lock Screen carry them, so they never change.
public enum NagNotificationConstants {
    public static let categoryIdentifier = "ADHOUSED_CHORE_NAG"
    public static let groupCategoryIdentifier = "ADHOUSED_CHORE_GROUP"
    public static let timerCategoryIdentifier = "ADHOUSED_TIMER"

    public static let actionComplete = "ADHOUSED_ACTION_COMPLETE"
    /// Starts a timer of the person's usual length. The name is from when it was always two minutes.
    public static let actionStart2MinTimer = "ADHOUSED_ACTION_START_2M"
    public static let actionSnooze2Hours = "ADHOUSED_ACTION_SNOOZE_2H"
    public static let actionExtendTimer = "ADHOUSED_ACTION_EXTEND_TIMER"
    /// Only offered by reminders delivered before version 2.
    public static let actionPause1Hour = "ADHOUSED_ACTION_PAUSE_1H"
    /// Only offered by reminders delivered before version 2.
    public static let actionAway3Hours = "ADHOUSED_ACTION_AWAY_3H"

    public static let requestPrefix = "adhoused.nag."
    /// Asks how it went a while after an alarm was silenced.
    static let checkInPrefix = "adhoused.checkin."
    static let testIdentifier = "adhoused.test"
    static let saveFailureIdentifier = "adhoused.not-saved"

    /// Values for `filterCriteria`. `ChoreRemindersFocusFilter` decides which of them get through during a Focus.
    public static let importantFilter = "important"
    public static let gentleFilter = "gentle"
    /// Someone started the timer a moment ago and is waiting for its end, so no Focus should hold it back.
    public static let timerFilter = "timer"

    /// The system keeps at most 64 pending notifications per app. This leaves room for the timer and check-ins.
    public static let maxBudgetSlots = 56
}
