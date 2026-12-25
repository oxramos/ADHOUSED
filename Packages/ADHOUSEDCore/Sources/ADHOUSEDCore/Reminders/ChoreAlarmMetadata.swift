#if canImport(AlarmKit) && os(iOS)
import AlarmKit

/// What a chore's alarm knows about its chore. Alarms scheduled by version 1 carry the same three fields, so they can
/// still be read.
@available(iOS 26.0, *)
public struct ChoreAlarmMetadata: AlarmMetadata {
    let taskIDString: String
    let taskTitle: String
    let roomTitle: String
    /// Missing in alarms from version 1.
    var look: LiveActivityLook?
}
#endif
