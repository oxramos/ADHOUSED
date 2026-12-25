#if canImport(AlarmKit) && os(iOS)
import AlarmKit
import AppIntents
import Foundation

/// The Stop button on a chore's alarm. It turns off the sound and nothing else: the chore stays as it is, and an
/// ordinary notification asks about it a while later. Stopping a loud noise doesn't take out the trash.
@available(iOS 26.1, *)
public struct SilenceChoreAlarmIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "Silence Chore Alarm"
    public static let isDiscoverable = false

    private static let checkInMinutes = 15

    @Parameter(title: "Chore")
    public var choreID: String

    @Parameter(title: "Name")
    public var choreTitle: String

    public init() {}

    init(choreID: String, choreTitle: String) {
        self.choreID = choreID
        self.choreTitle = choreTitle
    }

    @MainActor
    public func perform() async throws -> some IntentResult {
        guard let id = UUID(uuidString: choreID) else { return .result() }
        // Usually the system has stopped it already, which makes this throw.
        try? AlarmManager.shared.stop(id: id)
        // First, because it works even when the chores can't be read, for example before the first unlock.
        await NagBudgetScheduler.shared.checkIn(on: id, choreTitle: choreTitle, afterMinutes: Self.checkInMinutes)
        if let context = try? IntentHome.open() {
            await ReminderCoordinator.shared.reconcileAll(in: context)
        }
        return .result()
    }
}
#endif
