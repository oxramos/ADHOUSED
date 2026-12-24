import Foundation

/// One planned notification: a reminder for one chore, a reminder that covers several, or the weekly summary.
public struct PlannedNagSlot: Sendable, Equatable, Identifiable {
    public var id: String {
        let second = Int(fireDate.timeIntervalSince1970)
        if isWeeklyDigestSummary { return "digest-\(second)" }
        if isGroup { return "group-\(second)" }
        return isAlarmTime ? "alarm-\(taskID.uuidString)-\(second)" : "\(taskID.uuidString)-\(second)"
    }

    /// The chore, or the first of several.
    public let taskID: UUID
    public let taskTitle: String
    public let roomTitle: String
    public let fireDate: Date
    /// Counts the chore's reminders that day, starting at 1. Decides which line the notification uses.
    public let sequenceIndex: Int
    public let nagIntervalMinutes: Int
    /// For several chores, all of them together.
    public let estimatedMinutes: Int
    public let intensityTier: ReminderIntensityTier
    public let isWeeklyDigestSummary: Bool
    public let bundledTaskTitles: [String]
    public let firstStep: String
    /// The chores behind `bundledTaskTitles`, in the same order.
    public let bundledTaskIDs: [UUID]
    /// Every one of the combined chores is a small one.
    public let isQuickBundle: Bool
    /// Takes the place of an alarm the system doesn't let the app ring.
    public let isAlarmTime: Bool
    /// How many chores will be due by then if none get done, for the badge on the app's icon.
    public let dueCount: Int

    public init(
        taskID: UUID,
        taskTitle: String,
        roomTitle: String,
        fireDate: Date,
        sequenceIndex: Int,
        nagIntervalMinutes: Int,
        estimatedMinutes: Int,
        intensityTier: ReminderIntensityTier,
        isWeeklyDigestSummary: Bool = false,
        bundledTaskTitles: [String] = [],
        firstStep: String = "",
        bundledTaskIDs: [UUID] = [],
        isQuickBundle: Bool = false,
        isAlarmTime: Bool = false,
        dueCount: Int = 0
    ) {
        self.taskID = taskID
        self.taskTitle = taskTitle
        self.roomTitle = roomTitle
        self.fireDate = fireDate
        self.sequenceIndex = sequenceIndex
        self.nagIntervalMinutes = nagIntervalMinutes
        self.estimatedMinutes = estimatedMinutes
        self.intensityTier = intensityTier
        self.isWeeklyDigestSummary = isWeeklyDigestSummary
        self.bundledTaskTitles = bundledTaskTitles
        self.firstStep = firstStep
        self.bundledTaskIDs = bundledTaskIDs
        self.isQuickBundle = isQuickBundle
        self.isAlarmTime = isAlarmTime
        self.dueCount = dueCount
    }

    /// Several chores in one reminder.
    public var isGroup: Bool { !isWeeklyDigestSummary && bundledTaskIDs.count > 1 }

    /// Every chore the notification is about.
    public var choreIDs: [UUID] { bundledTaskIDs.isEmpty ? [taskID] : bundledTaskIDs }
}
