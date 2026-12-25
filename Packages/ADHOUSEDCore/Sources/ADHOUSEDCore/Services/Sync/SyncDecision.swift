import Foundation

/// What a sync does about one chore or person.
struct SyncDecision: Equatable {
    enum Local: Equatable {
        case keep
        case insert(SyncRecord)
        case update(SyncRecord)
        case delete
    }

    var local: Local = .keep
    /// What iCloud should hold, or `nil` when it needs no change.
    var push: SyncRecord?
}

extension SyncMerge {
    /// The smallest step between two edits. Version 1 ignores an edit that is less than a second or so newer.
    static let editStep: TimeInterval = 2

    /// Decides what happens to a record on this iPhone and in iCloud.
    ///
    /// Nothing is ever removed because it's missing somewhere. That takes `removedAt`, the time someone deleted it,
    /// and even then an edit made after the deletion brings the record back.
    static func decide(
        base: SyncRecord?,
        local: SyncRecord?,
        remote: SyncRecord?,
        removedAt: Date? = nil,
        rules: SyncRules
    ) -> SyncDecision {
        var comparable = remote
        if let removedAt {
            let remoteCameBack = remote?.wasEdited(after: removedAt) == true
            guard remoteCameBack || local?.wasEdited(after: removedAt) == true else {
                return removal(local: local, remote: remote, removedAt: removedAt, rules: rules)
            }
            if !remoteCameBack, let known = base ?? local {
                // The deletion hid the record in iCloud. It's coming back, so that isn't a change to keep.
                for name in rules.valuesWhenRemoved.keys { comparable?.values[name] = known[name] }
            }
        }

        switch (local, comparable, remote) {
        case (let local?, let comparable?, let remote?):
            return comparison(base: base, local: local, comparable: comparable, remote: remote, rules: rules)
        case (nil, _, let remote?):
            return SyncDecision(local: .insert(remote))
        case (let local?, _, nil):
            return SyncDecision(push: local)
        default:
            return SyncDecision()
        }
    }

    private static func comparison(
        base: SyncRecord?,
        local: SyncRecord,
        comparable: SyncRecord,
        remote: SyncRecord,
        rules: SyncRules
    ) -> SyncDecision {
        var merged = merge(base: base, local: local, remote: comparable, rules: rules)
        var decision = SyncDecision()
        if merged.values != remote.values {
            // Housekeeping, such as clearing what ran out, isn't an edit. Every iPhone does that by itself.
            if local.wasEdited(after: base?.editedAt ?? .distantPast) {
                merged.editedAt = max(merged.editedAt, remote.editedAt.addingTimeInterval(editStep))
            }
            decision.push = merged
        }
        if merged.values != local.values || merged.wasEdited(after: local.editedAt) {
            decision.local = .update(merged)
        }
        return decision
    }

    private static func removal(
        local: SyncRecord?,
        remote: SyncRecord?,
        removedAt: Date,
        rules: SyncRules
    ) -> SyncDecision {
        var decision = SyncDecision(local: local == nil ? .keep : .delete)
        if var hidden = remote, rules.valuesWhenRemoved.contains(where: { hidden[$0.key] != $0.value }) {
            hidden.values.merge(rules.valuesWhenRemoved) { _, new in new }
            hidden.editedAt = removedAt
            decision.push = hidden
        }
        return decision
    }
}
