import Foundation

/// Someone who is about to be added to the home.
struct PersonDraft: Codable, Equatable, Identifiable {
    var id = UUID()
    var name = ""
    var emoji: String

    /// Animals and things that stay recognizable at a small size.
    static let emojis = ["🦊", "🦦", "🐝", "🐻", "🐙", "🦉", "🐢", "🦄", "🐈‍⬛", "🐕", "🌿", "⚡️"]
    private static let accentHexes = [
        "#3E9B6C", "#3B66FF", "#D97736", "#8E5BD6", "#C2477F", "#1E93A8", "#8A7A1F", "#6B7280"
    ]

    /// Starts with an emoji that nobody else in the home has.
    init(besides taken: [String] = []) {
        emoji = Self.emojis.first { !taken.contains($0) } ?? Self.emojis[0]
    }

    var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// A color for the ring around the avatar that nobody else in the home has, as long as there are enough.
    static func accentHex(besides taken: [String]) -> String {
        accentHexes.first { !taken.contains($0) } ?? accentHexes[taken.count % accentHexes.count]
    }
}
