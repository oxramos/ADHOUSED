import Foundation

/// What a notification knows about itself: which chores it is about, and where a tap should lead.
public struct ReminderPayload: Equatable, Sendable {
    public var choreIDs: [UUID]
    public var isWeeklySummary = false
    /// Sent from Settings to show what reminders look like. Its buttons leave the chore alone.
    public var isTest = false

    private enum Key {
        static let chore = "taskID"
        static let chores = "choreIDs"
        static let weeklySummary = "isWeeklyDigestSummary"
        static let test = "isTest"
    }

    init(choreIDs: [UUID], isWeeklySummary: Bool = false, isTest: Bool = false) {
        self.choreIDs = choreIDs
        self.isWeeklySummary = isWeeklySummary
        self.isTest = isTest
    }

    /// Also reads notifications sent by earlier versions, which named a single chore.
    public init(userInfo: [AnyHashable: Any]) {
        let ids = userInfo[Key.chores] as? [String] ?? [userInfo[Key.chore] as? String].compactMap { $0 }
        choreIDs = ids.compactMap(UUID.init(uuidString:))
        isWeeklySummary = userInfo[Key.weeklySummary] as? Bool ?? false
        isTest = userInfo[Key.test] as? Bool ?? false
    }

    var userInfo: [String: Any] {
        [
            Key.chores: choreIDs.map(\.uuidString),
            Key.weeklySummary: isWeeklySummary,
            Key.test: isTest
        ]
    }

    /// The chore itself, or Today when there are several to choose from.
    public var route: AppRoute {
        guard !isWeeklySummary, choreIDs.count == 1, let chore = choreIDs.first else { return .today }
        return .chore(chore)
    }
}
