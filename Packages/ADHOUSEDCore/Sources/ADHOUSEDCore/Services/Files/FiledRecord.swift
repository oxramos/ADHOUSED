import Foundation

/// A chore, a person or a piece of history in a file. Its values have the same names as in iCloud, which are also the
/// names version 1 used in its files.
struct FiledRecord<Model: SyncedModel>: Codable {
    let id: UUID
    var createdAt: Date?
    /// Missing for history, which never changes, and for people in files from version 1.
    var updatedAt: Date?
    var values: [String: SyncValue]

    init(id: UUID, createdAt: Date? = nil, updatedAt: Date? = nil, values: [String: SyncValue]) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.values = values
    }

    // MARK: Codable

    private struct Name: CodingKey {
        static var id: Name { Name("id") }
        static var createdAt: Name { Name("createdAt") }
        static var updatedAt: Name { Name("updatedAt") }

        let stringValue: String
        var intValue: Int? { nil }

        init(_ name: String) { stringValue = name }
        init(stringValue: String) { self.init(stringValue) }
        init?(intValue: Int) { nil }
    }

    /// Values that the first files didn't have yet. A file that lacks any of the others is damaged.
    private static var addedLater: Set<String> { ["firstStep", "microStepsText"] }

    init(from decoder: any Decoder) throws {
        let file = try decoder.container(keyedBy: Name.self)
        id = try file.decode(UUID.self, forKey: .id)
        createdAt = try file.decodeIfPresent(Date.self, forKey: .createdAt)
        updatedAt = try file.decodeIfPresent(Date.self, forKey: .updatedAt)
        values = [:]
        for field in Model.syncFields {
            let name = Name(field.name)
            let isMissing = try !file.contains(name) || file.decodeNil(forKey: name)
            if isMissing, field.isOptional || Self.addedLater.contains(field.name) { continue }
            values[field.name] = switch field.kind {
            case .text: .text(try file.decode(String.self, forKey: name))
            case .number: .number(try file.decode(Int.self, forKey: name))
            case .flag: .number(try file.decode(Bool.self, forKey: name) ? 1 : 0)
            case .date: SyncValue(try file.decode(Date.self, forKey: name))
            }
        }
    }

    func encode(to encoder: any Encoder) throws {
        var file = encoder.container(keyedBy: Name.self)
        try file.encode(id, forKey: .id)
        try file.encodeIfPresent(createdAt, forKey: .createdAt)
        try file.encodeIfPresent(updatedAt, forKey: .updatedAt)
        for field in Model.syncFields {
            let name = Name(field.name)
            let value = values[field.name]
            switch field.kind {
            case .text: try file.encodeIfPresent(value?.text, forKey: name)
            case .number: try file.encodeIfPresent(value?.number, forKey: name)
            case .flag: try file.encodeIfPresent(value?.number.map { $0 != 0 }, forKey: name)
            case .date: try file.encodeIfPresent(value?.date, forKey: name)
            }
        }
    }
}
