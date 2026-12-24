import Foundation

/// One value the way iCloud keeps it.
enum SyncValue: Hashable, Sendable {
    case text(String)
    case number(Int)
    /// Whole milliseconds since 1970. iCloud keeps no more than that, so a date that went there and back still
    /// compares equal to the one it came from.
    case date(milliseconds: Int64)
    case data(Data)

    init(_ date: Date) {
        self = .date(milliseconds: Int64((date.timeIntervalSince1970 * 1000).rounded()))
    }

    var text: String? {
        if case .text(let text) = self { text } else { nil }
    }

    var number: Int? {
        if case .number(let number) = self { number } else { nil }
    }

    var date: Date? {
        if case .date(let milliseconds) = self { Date(timeIntervalSince1970: Double(milliseconds) / 1000) } else { nil }
    }

    var data: Data? {
        if case .data(let data) = self { data } else { nil }
    }
}

/// Stored as one short string per value, because the ledger holds thousands of them.
extension SyncValue: Codable {
    init(from decoder: any Decoder) throws {
        let stored = try decoder.singleValueContainer().decode(String.self)
        let content = String(stored.dropFirst())
        let value: SyncValue? = switch stored.first {
        case "t": .text(content)
        case "n": Int(content).map(SyncValue.number)
        case "d": Int64(content).map(SyncValue.date)
        case "b": Data(base64Encoded: content).map(SyncValue.data)
        default: nil
        }
        guard let value else {
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Unknown kind of value")
            )
        }
        self = value
    }

    func encode(to encoder: any Encoder) throws {
        let stored = switch self {
        case .text(let text): "t" + text
        case .number(let number): "n\(number)"
        case .date(let milliseconds): "d\(milliseconds)"
        case .data(let data): "b" + data.base64EncodedString()
        }
        var container = encoder.singleValueContainer()
        try container.encode(stored)
    }
}
