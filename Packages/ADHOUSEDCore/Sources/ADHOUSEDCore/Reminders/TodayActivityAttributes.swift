#if os(iOS)
import ActivityKit
import Foundation

/// Today's chores on the Lock Screen and in the Dynamic Island. One activity moves from chore to chore as
/// they get done, instead of one activity per chore.
public struct TodayActivityAttributes: ActivityAttributes, Sendable {
    public struct Chore: Codable, Hashable, Identifiable, Sendable {
        public var id: UUID
        public var title: String
        public var iconSymbol: String
        public var roomTitle: String
        public var minutes: Int
        public var fill: Double
        public var stage: FreshnessStage
        public var firstStep: String?

        public init(
            id: UUID,
            title: String,
            iconSymbol: String,
            roomTitle: String,
            minutes: Int,
            fill: Double,
            stage: FreshnessStage,
            firstStep: String?
        ) {
            self.id = id
            self.title = title
            self.iconSymbol = iconSymbol
            self.roomTitle = roomTitle
            self.minutes = minutes
            self.fill = fill
            self.stage = stage
            self.firstStep = firstStep
        }
    }

    public struct FinishedChore: Codable, Hashable, Sendable {
        public var id: UUID
        public var title: String
        /// Undo is offered until then. The activity's stale date matches, so the offer disappears on time.
        public var undoUntil: Date

        public init(id: UUID, title: String, undoUntil: Date) {
            self.id = id
            self.title = title
            self.undoUntil = undoUntil
        }
    }

    public struct ContentState: Codable, Hashable, Sendable {
        /// The current chore first, then what follows. At most three, to stay well inside ActivityKit's 4 KB limit.
        public var upNext: [Chore]
        public var remainingCount: Int
        public var remainingMinutes: Int
        public var doneCount: Int
        public var justFinished: FinishedChore?
        public var pausedUntil: Date?
        public var themePresetRaw: String
        /// `nil` follows the system appearance.
        public var prefersDark: Bool?

        public init(
            upNext: [Chore],
            remainingCount: Int,
            remainingMinutes: Int,
            doneCount: Int,
            justFinished: FinishedChore? = nil,
            pausedUntil: Date? = nil,
            themePresetRaw: String,
            prefersDark: Bool? = nil
        ) {
            self.upNext = Array(upNext.prefix(3))
            self.remainingCount = remainingCount
            self.remainingMinutes = remainingMinutes
            self.doneCount = doneCount
            self.justFinished = justFinished
            self.pausedUntil = pausedUntil
            self.themePresetRaw = themePresetRaw
            self.prefersDark = prefersDark
        }
    }

    public var day: Date

    public init(day: Date) {
        self.day = day
    }
}

/// A running chore timer on the Lock Screen and in the Dynamic Island.
public struct FocusTimerActivityAttributes: ActivityAttributes, Sendable {
    public struct ContentState: Codable, Hashable, Sendable {
        public enum Phase: Codable, Hashable, Sendable {
            /// The system animates the countdown between these dates. After `end`, the activity is stale: time's up.
            case running(start: Date, end: Date)
            case paused(secondsLeft: Int, fractionLeft: Double)
            case done(minutesSpent: Int)
        }

        public var phase: Phase
        public var nextStep: String?
        public var themePresetRaw: String
        /// `nil` follows the system appearance.
        public var prefersDark: Bool?

        public init(phase: Phase, nextStep: String?, themePresetRaw: String, prefersDark: Bool? = nil) {
            self.phase = phase
            self.nextStep = nextStep
            self.themePresetRaw = themePresetRaw
            self.prefersDark = prefersDark
        }
    }

    public var choreID: UUID
    public var choreTitle: String
    public var iconSymbol: String
    public var roomTitle: String

    public init(choreID: UUID, choreTitle: String, iconSymbol: String, roomTitle: String) {
        self.choreID = choreID
        self.choreTitle = choreTitle
        self.iconSymbol = iconSymbol
        self.roomTitle = roomTitle
    }
}
#endif
