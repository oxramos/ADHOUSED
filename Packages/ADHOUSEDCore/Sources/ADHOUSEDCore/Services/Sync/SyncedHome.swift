import Foundation

/// The home as one record. Its name and hours come from the database. Breaks, the home's own catalog chores and the
/// weekly summary come from the shared settings.
///
/// Every break and catalog chore is a value of its own, so one added on each iPhone at the same time both survive.
struct SyncedHome {
    let household: Household
    let preferences: ADHOUSEDPreferences

    private static let householdFields: [SyncField<Household>] = [
        .text("name", \.name),
        .number("awakeStartMinutes", \.awakeStartMinutes),
        .number("awakeEndMinutes", \.awakeEndMinutes),
        .date("awayPauseUntil", \.awayPauseUntil)
    ]
    private static let breaks = SyncedList<VacationBreakWindow>(name: "vacationBreaksJSON", prefix: "break:") {
        $0.id.uuidString
    }
    private static let templates = SyncedList<StarterChoreTemplate>(name: "customCatalogJSON", prefix: "template:") {
        $0.id
    }
    private static let summaryName = "openChoresDigestConfigJSON"

    static let rules = SyncRules(
        optional: Set(householdFields.filter(\.isOptional).map(\.name)),
        listPrefixes: [breaks.prefix, templates.prefix]
    )

    // MARK: This iPhone

    var record: SyncRecord {
        var values = Self.householdFields.values(of: household)
        values.merge(Self.breaks.entries(for: preferences.vacationBreaks)) { _, new in new }
        values.merge(Self.templates.entries(for: preferences.customCatalogTemplates)) { _, new in new }
        values[Self.summaryName] = SyncedJSON.value(preferences.openChoresDigestConfig)
        return SyncRecord(values: values, editedAt: household.updatedAt)
    }

    func apply(_ record: SyncRecord) {
        let current = self.record
        Self.householdFields.apply(record.values, to: household)
        household.updatedAt = record.editedAt

        if Self.breaks.differs(record, from: current) {
            preferences.vacationBreaks = Self.breaks.items(in: record).sorted { $0.startDate < $1.startDate }
        }
        if Self.templates.differs(record, from: current) {
            let order = preferences.customCatalogTemplates.map(\.id)
            func position(_ template: StarterChoreTemplate) -> Int { order.firstIndex(of: template.id) ?? order.count }
            preferences.customCatalogTemplates = Self.templates.items(in: record)
                .sorted { (position($0), $0.title) < (position($1), $1.title) }
        }
        if record[Self.summaryName] != current[Self.summaryName],
           let summary: OpenChoresDigestConfig = SyncedJSON.item(record[Self.summaryName]) {
            preferences.openChoresDigestConfig = summary
        }
    }

    // MARK: iCloud

    /// Reads the home the way iCloud keeps it. A list that can't be read, because a newer app version wrote it,
    /// counts as unchanged since `base`.
    static func record(
        fromCloud values: [String: SyncValue],
        editedAt: Date,
        base: SyncRecord?,
        local: SyncRecord,
        now: Date
    ) -> SyncRecord {
        var result: [String: SyncValue] = [:]
        for field in householdFields { result[field.name] = values[field.name] }

        if let planned = breaks.items(fromCloud: values) {
            // Version 1 leaves ended breaks in the list after the chores made up for them. Taking one in would make
            // up for the same days twice.
            let relevant = planned.filter { $0.endDate > now || breaks.contains($0, in: base) || breaks.contains($0, in: local) }
            result.merge(breaks.entries(for: relevant)) { _, new in new }
        } else {
            result.merge(breaks.entries(in: base)) { _, new in new }
        }
        if let own = templates.items(fromCloud: values) {
            result.merge(templates.entries(for: own)) { _, new in new }
        } else {
            result.merge(templates.entries(in: base)) { _, new in new }
        }
        let summary: OpenChoresDigestConfig? = SyncedJSON.item(values[summaryName])
        result[summaryName] = summary.flatMap(SyncedJSON.value) ?? base?[summaryName]
        return SyncRecord(values: result, editedAt: editedAt)
    }

    /// The home the way iCloud keeps it, which is how version 1 reads it too.
    static func cloudValues(of record: SyncRecord) -> [String: SyncValue] {
        var values: [String: SyncValue] = [:]
        for field in householdFields { values[field.name] = record[field.name] }
        values[breaks.name] = SyncedJSON.data(breaks.items(in: record).sorted { $0.startDate < $1.startDate })
        values[templates.name] = SyncedJSON.data(templates.items(in: record).sorted { $0.title < $1.title })
        let summary: OpenChoresDigestConfig? = SyncedJSON.item(record[summaryName])
        values[summaryName] = summary.flatMap(SyncedJSON.data)
        return values
    }
}

/// A list that iCloud keeps as one piece of JSON and that is merged entry by entry here.
private struct SyncedList<Item: Codable> {
    let name: String
    let prefix: String
    let id: (Item) -> String

    func entries(for items: [Item]) -> [String: SyncValue] {
        items.reduce(into: [:]) { entries, item in entries[prefix + id(item)] = SyncedJSON.value(item) }
    }

    func entries(in record: SyncRecord?) -> [String: SyncValue] {
        (record?.values ?? [:]).filter { $0.key.hasPrefix(prefix) }
    }

    func items(in record: SyncRecord) -> [Item] {
        entries(in: record).values.compactMap { SyncedJSON.item($0) }
    }

    func items(fromCloud values: [String: SyncValue]) -> [Item]? {
        SyncedJSON.item(values[name])
    }

    func contains(_ item: Item, in record: SyncRecord?) -> Bool {
        record?[prefix + id(item)] != nil
    }

    func differs(_ record: SyncRecord, from other: SyncRecord) -> Bool {
        entries(in: record) != entries(in: other)
    }
}

/// JSON that is always written the same way, so equal settings compare equal.
private enum SyncedJSON {
    static func data(_ item: some Encodable) -> SyncValue? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return (try? encoder.encode(item)).map(SyncValue.data)
    }

    static func value(_ item: some Encodable) -> SyncValue? {
        data(item)?.data.map { .text(String(decoding: $0, as: UTF8.self)) }
    }

    static func item<Item: Decodable>(_ value: SyncValue?) -> Item? {
        guard let json = value?.data ?? value?.text.map({ Data($0.utf8) }) else { return nil }
        return try? JSONDecoder().decode(Item.self, from: json)
    }
}
