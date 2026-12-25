import Foundation

/// How fresh a chore is at one moment, and when it's due.
public struct TaskFreshnessSnapshot: Sendable, Equatable {
    /// 1 when the chore was just done and 0 when it's due, for drawing.
    public let batteryFill: Double
    /// The same, but below 0 once the chore is waiting. Only meant for sorting.
    public let rawFreshnessRatio: Double
    public let stage: FreshnessStage
    /// When the chore is due, or since when it has been waiting.
    public let dueDate: Date
    public let isActionableToday: Bool
    /// Postponed, paused or on a break, whatever its schedule says.
    public let isDeferredPastToday: Bool
    /// Open for whoever has time. Such a chore never becomes due.
    public let isOpenFlexiblePickup: Bool

    public init(
        batteryFill: Double,
        rawFreshnessRatio: Double,
        stage: FreshnessStage,
        dueDate: Date,
        isActionableToday: Bool = false,
        isDeferredPastToday: Bool = false,
        isOpenFlexiblePickup: Bool = false
    ) {
        self.batteryFill = batteryFill
        self.rawFreshnessRatio = rawFreshnessRatio
        self.stage = stage
        self.dueDate = dueDate
        self.isActionableToday = isActionableToday
        self.isDeferredPastToday = isDeferredPastToday
        self.isOpenFlexiblePickup = isOpenFlexiblePickup
    }
}

extension TaskFreshnessSnapshot {
    /// The same chore while it waits for something else to end. It asks for nothing until then.
    func resting(until end: Date) -> TaskFreshnessSnapshot {
        TaskFreshnessSnapshot(
            batteryFill: max(0.35, batteryFill),
            rawFreshnessRatio: rawFreshnessRatio,
            stage: .warming,
            dueDate: max(dueDate, end),
            isDeferredPastToday: true
        )
    }
}
