import Foundation

/// Finds out when a line in quick add is finished. The field grows with long names, and a field that can do that turns
/// Return into a line break, so the line breaks are what to look for.
enum QuickAddLines {
    /// The finished chores in the field, or `nil` while someone is still typing.
    static func finished(in text: String, before: String) -> [String]? {
        guard text.contains(where: \.isNewline) else { return nil }
        // Return in the middle of a line finishes all of it.
        if text.filter({ !$0.isNewline }) == before { return before.isEmpty ? [] : [before] }

        let lines = text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingPrefix(listMarker).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return lines.count <= longestList ? lines : [lines.joined(separator: " ")]
    }

    /// Anything longer isn't a list of chores but something pasted by accident.
    private static let longestList = 30

    /// "- ", "• ", "1. ", "[ ] " and the like at the start of lines copied from a list.
    private static var listMarker: some RegexComponent {
        #/\s*(?:[-–—*•◦]|\d{1,2}[.)]|\[[ xX]?\])\s+/#
    }
}
