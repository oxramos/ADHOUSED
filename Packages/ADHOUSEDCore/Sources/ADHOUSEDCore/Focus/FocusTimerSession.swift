import Foundation

/// One running (or paused) chore timer. Value type with pure time math, so the app, the Live Activity
/// and tests all agree on what "3 minutes left" means.
public struct FocusTimerSession: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public let taskID: UUID
    public var taskTitle: String
    public var iconSymbol: String
    public var room: RoomCategory
    public var steps: [String]
    public var finishedStepIndexes: [Int]
    public let startedAt: Date
    /// Length of the current countdown: the planned time plus anything added while it was still running.
    public private(set) var plannedSeconds: TimeInterval
    /// When the timer reaches zero. Only meaningful while running.
    public private(set) var endsAt: Date
    /// Seconds left at the moment of pausing, or `nil` while running. Negative when paused after time ran out.
    public private(set) var remainingWhenPaused: TimeInterval?
    private var pausedAt: Date?
    private var totalPausedSeconds: TimeInterval

    public init(
        id: UUID = UUID(),
        taskID: UUID,
        taskTitle: String,
        iconSymbol: String,
        room: RoomCategory,
        steps: [String] = [],
        minutes: Int,
        startedAt: Date = .now
    ) {
        let seconds = TimeInterval(max(1, minutes) * 60)
        self.id = id
        self.taskID = taskID
        self.taskTitle = taskTitle
        self.iconSymbol = iconSymbol
        self.room = room
        self.steps = steps
        self.finishedStepIndexes = []
        self.startedAt = startedAt
        self.plannedSeconds = seconds
        self.endsAt = startedAt.addingTimeInterval(seconds)
        self.remainingWhenPaused = nil
        self.pausedAt = nil
        self.totalPausedSeconds = 0
    }

    public var isPaused: Bool { remainingWhenPaused != nil }

    /// Seconds left, never below zero.
    public func remaining(at now: Date = .now) -> TimeInterval {
        max(0, remainingWhenPaused ?? endsAt.timeIntervalSince(now))
    }

    public func isTimeUp(at now: Date = .now) -> Bool {
        remaining(at: now) <= 0
    }

    /// Share of the planned time still left: 1 at the start, 0 when time is up.
    public func fractionRemaining(at now: Date = .now) -> Double {
        guard plannedSeconds > 0 else { return 0 }
        return min(1, max(0, remaining(at: now) / plannedSeconds))
    }

    /// Seconds actually spent working, leaving out pauses and including time past zero. After a forgotten timer nobody
    /// knows how long the chore really took, so only the time on the timer counts.
    public func activeSeconds(at now: Date = .now) -> Int {
        let end = pausedAt ?? (isForgotten(at: now) ? endsAt : now)
        return max(0, Int((end.timeIntervalSince(startedAt) - totalPausedSeconds).rounded()))
    }

    /// The span a system countdown view should draw. Its length equals `plannedSeconds`.
    public var countdownInterval: ClosedRange<Date> {
        endsAt.addingTimeInterval(-plannedSeconds)...endsAt
    }

    public var nextStep: String? {
        steps.indices.first { !finishedStepIndexes.contains($0) }.map { steps[$0] }
    }

    public mutating func pause(at now: Date = .now) {
        guard !isPaused else { return }
        remainingWhenPaused = endsAt.timeIntervalSince(now)
        pausedAt = now
    }

    public mutating func resume(at now: Date = .now) {
        guard let left = remainingWhenPaused else { return }
        endsAt = now.addingTimeInterval(left)
        if let pausedAt {
            totalPausedSeconds += max(0, now.timeIntervalSince(pausedAt))
        }
        remainingWhenPaused = nil
        pausedAt = nil
    }

    /// Adds time. After zero this starts a new countdown from now, and a paused timer starts again.
    public mutating func extend(byMinutes minutes: Int, at now: Date = .now) {
        let extra = TimeInterval(max(1, minutes) * 60)
        if isPaused { resume(at: now) }
        if isTimeUp(at: now) {
            plannedSeconds = extra
            endsAt = now.addingTimeInterval(extra)
        } else {
            plannedSeconds += extra
            endsAt = endsAt.addingTimeInterval(extra)
        }
    }

    /// Makes the countdown longer or shorter and keeps the time it has already run. When that was longer than the new
    /// length, a new countdown starts now.
    public mutating func setLength(minutes: Int, at now: Date = .now) {
        let length = TimeInterval(max(1, minutes) * 60)
        let alreadyRun = plannedSeconds - remaining(at: now)
        let left = alreadyRun < length ? length - alreadyRun : length
        plannedSeconds = length
        if isPaused {
            remainingWhenPaused = left
        } else {
            endsAt = now.addingTimeInterval(left)
        }
    }

    /// Follows an edit of the chore's steps. The ones that were ticked off stay that way, wherever they are now.
    mutating func replaceSteps(with newSteps: [String]) {
        var finished = finishedStepIndexes.filter(steps.indices.contains).map { steps[$0] }
        steps = newSteps
        finishedStepIndexes = newSteps.indices.filter { index in
            guard let match = finished.firstIndex(of: newSteps[index]) else { return false }
            finished.remove(at: match)
            return true
        }
    }

    public mutating func toggleStep(at index: Int) {
        guard steps.indices.contains(index) else { return }
        if let position = finishedStepIndexes.firstIndex(of: index) {
            finishedStepIndexes.remove(at: position)
        } else {
            finishedStepIndexes.append(index)
        }
    }
}
