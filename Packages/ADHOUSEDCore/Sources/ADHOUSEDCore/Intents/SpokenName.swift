import Foundation

/// What people call a chore out loud. Nobody asks Siri to mark "Load the dishwasher" done.
enum SpokenName {
    /// One for each title, in the same order. Where two chores would answer to the same name neither gets it, so that
    /// Siri never checks off the wrong one.
    static func names(for titles: [String]) -> [String?] {
        let names = titles.map(name)
        var chores: [String: Int] = [:]
        for name in titles + names.compactMap({ $0 }) { chores[name.lowercased(), default: 0] += 1 }
        return names.map { name in name.flatMap { chores[$0.lowercased()] == 1 ? $0 : nil } }
    }

    static func isArticle(_ word: some StringProtocol) -> Bool {
        ["the", "a", "an", "my", "our"].contains(word.lowercased())
    }

    /// Everything after the first article: "trash and recycling" for "Take out the trash and recycling".
    private static func name(for title: String) -> String? {
        let words = title.split(whereSeparator: \.isWhitespace)
        guard let article = words.firstIndex(where: isArticle), article + 1 < words.endIndex else { return nil }
        return words[(article + 1)...].joined(separator: " ")
    }
}
