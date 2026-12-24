#if canImport(AlarmKit) && os(iOS)
import AlarmKit
import Foundation
import SwiftUI
import os

/// Keeps the system's alarms in line with the plan. An alarm has the id of its chore, so a chore never has two.
@available(iOS 26.1, *)
@MainActor
enum ChoreAlarmScheduler {
    private static let log = Logger(subsystem: "ADHOUSED", category: "Alarms")

    static var isAllowed: Bool { AlarmManager.shared.authorizationState == .authorized }

    /// Turns off alarms that are ringing for chores that are done, put off, or somebody else's by now.
    static func silence(exceptFor dueChoreIDs: Set<UUID>) {
        for alarm in existingAlarms where alarm.state == .alerting && !dueChoreIDs.contains(alarm.id) {
            try? AlarmManager.shared.stop(id: alarm.id)
        }
    }

    /// Alarms that haven't changed stay untouched. One that is ringing right now is left to the person hearing it.
    static func schedule(_ planned: [PlannedChoreAlarm], look: LiveActivityLook) async {
        guard isAllowed else { return }
        let existing = existingAlarms
        let ringingIDs = Set(existing.filter { $0.state == .alerting }.map(\.id))
        let plannedIDs = Set(planned.map(\.choreID))
        var known = fingerprints.filter { known in existing.contains { $0.id.uuidString == known.key } }

        for alarm in existing where !plannedIDs.contains(alarm.id) && !ringingIDs.contains(alarm.id) {
            try? AlarmManager.shared.cancel(id: alarm.id)
        }
        for alarm in planned where !ringingIDs.contains(alarm.choreID) {
            let fingerprint = fingerprint(of: alarm, look: look)
            guard known[alarm.choreID.uuidString] != fingerprint else { continue }
            if existing.contains(where: { $0.id == alarm.choreID }) {
                try? AlarmManager.shared.cancel(id: alarm.choreID)
            }
            do {
                _ = try await AlarmManager.shared.schedule(
                    id: alarm.choreID,
                    configuration: configuration(alarm, look: look)
                )
                known[alarm.choreID.uuidString] = fingerprint
            } catch {
                known[alarm.choreID.uuidString] = nil
                log.error("An alarm wasn't scheduled: \(error)")
            }
        }
        fingerprints = known
    }

    private static var existingAlarms: [Alarm] { (try? AlarmManager.shared.alarms) ?? [] }

    private static func configuration(
        _ alarm: PlannedChoreAlarm,
        look: LiveActivityLook
    ) -> AlarmManager.AlarmConfiguration<ChoreAlarmMetadata> {
        let theme = look.themeOnBlack
        let done = AlarmButton(text: "Done", textColor: theme.onAccentPrimary, systemImageName: "checkmark")
        let alert = AlarmPresentation.Alert(
            title: "\(alarm.title)",
            secondaryButton: done,
            secondaryButtonBehavior: .custom
        )
        let choreID = alarm.choreID.uuidString
        return .alarm(
            schedule: .fixed(alarm.date),
            attributes: AlarmAttributes(
                presentation: AlarmPresentation(alert: alert),
                metadata: ChoreAlarmMetadata(
                    taskIDString: choreID,
                    taskTitle: alarm.title,
                    roomTitle: alarm.roomTitle,
                    look: look
                ),
                tintColor: theme.accentPrimary
            ),
            // Stop only makes it quiet. Whether the chore is done is a different question.
            stopIntent: SilenceChoreAlarmIntent(choreID: choreID, choreTitle: alarm.title),
            secondaryIntent: CompleteTaskIntent(taskIDString: choreID, fromWidgetUndoable: true)
        )
    }

    // MARK: Telling two versions of an alarm apart

    private static let fingerprintsKey = "adhoused.alarmFingerprints"

    /// The system doesn't say what an alarm looks like, so the app remembers.
    private static var fingerprints: [String: String] {
        get { SharedAppGroup.sharedUserDefaults.dictionary(forKey: fingerprintsKey) as? [String: String] ?? [:] }
        set { SharedAppGroup.sharedUserDefaults.set(newValue, forKey: fingerprintsKey) }
    }

    private static func fingerprint(of alarm: PlannedChoreAlarm, look: LiveActivityLook) -> String {
        [
            String(Int(alarm.date.timeIntervalSince1970)),
            alarm.title,
            alarm.roomTitle,
            look.themeOnBlack.accentPrimary.hexColor.hexString
        ].joined(separator: "\n")
    }
}
#endif
