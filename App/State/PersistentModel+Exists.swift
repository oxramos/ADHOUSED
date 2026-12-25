import SwiftData

extension PersistentModel {
    /// Whether it can still be read. Something that was just deleted stays in the snapshot on screen until the next one
    /// is made, and reading it would crash.
    var stillExists: Bool { !isDeleted && modelContext != nil }
}
