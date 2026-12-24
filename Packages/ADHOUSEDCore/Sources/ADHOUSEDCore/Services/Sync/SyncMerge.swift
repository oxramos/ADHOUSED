import Foundation

/// A chore, person or home as named values, which is the form in which two iPhones compare them.
struct SyncRecord: Codable, Hashable, Sendable {
    var values: [String: SyncValue]
    /// When it was last edited. Only matters when both sides changed the same thing.
    var editedAt: Date

    subscript(name: String) -> SyncValue? { values[name] }

    /// Dates lose a fraction of a millisecond on the way to iCloud, so "after" means clearly after.
    func wasEdited(after date: Date) -> Bool {
        editedAt.timeIntervalSince(date) > 0.01
    }
}

/// How the values of one kind of record belong together.
struct SyncRules: Sendable {
    /// Values that only make sense together, such as "every", "2" and "weeks". One side decides all of them.
    var groups: [[String]] = []
    /// Values that may be missing on purpose, such as a pause that ended. Any other missing value means that the
    /// app version that wrote the record didn't know it.
    var optional: Set<String> = []
    /// Numbers that only count up, so both sides' additions are kept.
    var counters: Set<String> = []
    /// The value that decides its group when both sides changed it: the later date wins, whoever saved last.
    var laterDateWins: Set<String> = []
    /// Names that start like this are entries of a list. An entry missing on one side is new on the other one.
    var listPrefixes: [String] = []
    /// How app versions that don't know about deletions should see a deleted record: hidden, with its history intact.
    var valuesWhenRemoved: [String: SyncValue] = [:]

    func isListEntry(_ name: String) -> Bool {
        listPrefixes.contains { name.hasPrefix($0) }
    }

    func mayBeMissing(_ name: String) -> Bool {
        optional.contains(name) || isListEntry(name)
    }

    /// Splits names into the groups that are decided together. Names without a group stand alone.
    fileprivate func decisions(covering names: Set<String>) -> [[String]] {
        let grouped = Set(groups.joined())
        return groups + names.subtracting(grouped).sorted().map { [$0] }
    }
}

/// Decides what a chore, person or home looks like after two iPhones changed it independently.
///
/// `base` is what both sides last agreed on. Comparing each side with it shows who changed what without trusting
/// either clock, so an edit to a title on one iPhone and a completion on the other both survive. Clocks only decide
/// when both sides changed the same thing: the newer edit wins, and iCloud's version wins a tie.
enum SyncMerge {
    static func merge(
        base: SyncRecord?,
        local: SyncRecord,
        remote: SyncRecord,
        rules: SyncRules
    ) -> SyncRecord {
        // Often this is iCloud returning what was sent from here, after an answer that got lost. Going on would count
        // the same completion twice.
        if local.values == remote.values {
            return SyncRecord(values: local.values, editedAt: max(local.editedAt, remote.editedAt))
        }
        guard let base else {
            return mergeStrangers(local: local, remote: remote, rules: rules)
        }
        // Edits only ever get newer. An older one means that version 1 couldn't read iCloud and sent its old copies.
        let remote = base.wasEdited(after: remote.editedAt) ? base : remote.filled(from: base, rules: rules)
        let names = Set(base.values.keys).union(local.values.keys).union(remote.values.keys)
        let localIsNewer = local.editedAt > remote.editedAt
        var merged: [String: SyncValue] = [:]

        for group in rules.decisions(covering: names) {
            if let name = group.first, rules.counters.contains(name) {
                let added = (local[name]?.number ?? 0) - (base[name]?.number ?? 0)
                merged[name] = .number(max(0, (remote[name]?.number ?? 0) + added))
                continue
            }
            let changedHere = group.contains { local[$0] != base[$0] }
            let changedThere = group.contains { remote[$0] != base[$0] }
            let winner = switch (changedHere, changedThere) {
            case (false, _): remote
            case (true, false): local
            case (true, true): conflictWinner(for: group, local: local, remote: remote, localIsNewer: localIsNewer, rules: rules)
            }
            for name in group { merged[name] = winner[name] }
        }
        return SyncRecord(values: merged, editedAt: max(local.editedAt, remote.editedAt))
    }

    /// What both sides last agreed on, for a record that was sent to iCloud without ever getting an answer.
    ///
    /// Where iCloud has what was sent, the change arrived. Without knowing that, iCloud's version would look like
    /// someone else's edit, and undo one made here since.
    static func agreed(base: SyncRecord?, sent: SyncRecord?, remote: SyncRecord?, rules: SyncRules) -> SyncRecord? {
        guard let sent, let remote else { return base }
        guard var agreed = base, remote.values != sent.values else { return sent }
        for group in rules.decisions(covering: Set(agreed.values.keys).union(sent.values.keys))
        where !group.contains(where: rules.counters.contains) && group.allSatisfy({ remote[$0] == sent[$0] }) {
            for name in group { agreed.values[name] = sent[name] }
        }
        return agreed
    }

    private static func conflictWinner(
        for group: [String],
        local: SyncRecord,
        remote: SyncRecord,
        localIsNewer: Bool,
        rules: SyncRules
    ) -> SyncRecord {
        if let name = group.first(where: rules.laterDateWins.contains) {
            return (local[name]?.date ?? .distantPast) > (remote[name]?.date ?? .distantPast) ? local : remote
        }
        return localIsNewer ? local : remote
    }

    /// Both sides have it but never compared notes, for example right after updating from version 1. The newer
    /// one wins as a whole, because nothing tells which of its values are newer.
    private static func mergeStrangers(local: SyncRecord, remote: SyncRecord, rules: SyncRules) -> SyncRecord {
        let (newer, older) = local.editedAt > remote.editedAt ? (local, remote) : (remote, local)
        var merged = newer.filled(from: older, rules: rules)
        for name in rules.counters {
            let highest = max(local[name]?.number ?? 0, remote[name]?.number ?? 0)
            merged.values[name] = .number(highest)
        }
        for (name, value) in older.values where rules.isListEntry(name) && merged[name] == nil {
            merged.values[name] = value
        }
        return merged
    }
}

private extension SyncRecord {
    /// Takes over values that this side doesn't know, which is different from values it cleared.
    func filled(from other: SyncRecord, rules: SyncRules) -> SyncRecord {
        var filled = self
        for (name, value) in other.values where values[name] == nil && !rules.mayBeMissing(name) {
            filled.values[name] = value
        }
        return filled
    }
}
