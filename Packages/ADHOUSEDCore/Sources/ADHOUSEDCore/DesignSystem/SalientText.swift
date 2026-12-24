import Foundation
import SwiftUI

public enum SalientTextFormatter {
    /// Generates an `AttributedString` where the leading fixation stem (~40% of letters) of each word
    /// is bolded so readers anchor onto word shapes quickly without skimming drift.
    public static func format(_ text: String, bionicEnabled: Bool) -> AttributedString {
        guard bionicEnabled, !text.isEmpty else {
            return AttributedString(text)
        }

        var output = AttributedString()
        let parts = text.split(separator: " ", omittingEmptySubsequences: false)

        for (index, rawWord) in parts.enumerated() {
            if index > 0 {
                output.append(AttributedString(" "))
            }
            let word = String(rawWord)
            guard !word.isEmpty else { continue }

            let letterIndices = word.indices.filter { word[$0].isLetter || word[$0].isNumber }
            guard !letterIndices.isEmpty else {
                output.append(AttributedString(word))
                continue
            }

            let boldLetterCount = max(1, Int(ceil(Double(letterIndices.count) * 0.42)))
            let cutoffCharIndex = letterIndices[min(letterIndices.count - 1, boldLetterCount - 1)]
            let splitAfter = word.index(after: cutoffCharIndex)

            var prefixAttr = AttributedString(String(word[..<splitAfter]))
            prefixAttr.inlinePresentationIntent = .stronglyEmphasized

            let suffixAttr = AttributedString(String(word[splitAfter...]))
            output.append(prefixAttr)
            output.append(suffixAttr)
        }

        return output
    }
}

/// Themed text that honors the "bold word starts" reading aid. Use it for chore titles and steps.
public struct SalientText: View {
    @Environment(\.adhousedTheme) private var theme
    private let text: String
    private let style: ThemeTextStyle
    private let color: Color?
    private let lineLimit: Int?
    private let bionicEnabled: Bool?

    public init(
        _ text: String,
        style: ThemeTextStyle = .cardTitle,
        color: Color? = nil,
        lineLimit: Int? = nil,
        bionicEnabled: Bool? = nil
    ) {
        self.text = text
        self.style = style
        self.color = color
        self.lineLimit = lineLimit
        self.bionicEnabled = bionicEnabled
    }

    public var body: some View {
        let isBionic = bionicEnabled ?? ADHOUSEDPreferences.shared.bionicReadingEnabled
        Text(SalientTextFormatter.format(text, bionicEnabled: isBionic))
            .themeFont(style, in: theme)
            .foregroundStyle(color ?? theme.primaryInk)
            .lineLimit(lineLimit)
            .fixedSize(horizontal: false, vertical: true)
    }
}
