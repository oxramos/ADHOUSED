import ADHOUSEDCore
import SwiftUI

/// Who is who in the chart. Everyone keeps their own color, whatever the order.
struct ChartPeople {
    struct Person: Identifiable {
        /// `nil` stands for people who have left the home.
        let id: UUID?
        let name: String
        let emoji: String?
        let color: Color

        /// "🦊 Alex".
        var title: String { [emoji, name].compactMap { $0 }.joined(separator: " ") }
    }

    /// Everyone with a win in the last four weeks. Empty in a home with one person, where the color means nothing.
    let everyone: [Person]
    private let onlyColor: Color

    init(in home: HouseholdSnapshot, weeks: [WinsPeriod], theme: ADHOUSEDThemeTokens) {
        onlyColor = theme.accentPrimary
        guard home.isShared else {
            everyone = []
            return
        }
        let card = theme.cardSurface.hexColor
        let winners = Set(weeks.flatMap { $0.shares.map(\.memberID) })
        var people = home.members.filter { winners.contains($0.id) }.map { member in
            Person(
                id: member.id,
                name: member.displayName,
                emoji: member.emoji,
                // People choose their color, so it may need a nudge to stand out from this theme's cards.
                color: Color(Color(hex: member.accentHex).hexColor.readable(on: [card], minimumContrast: 3))
            )
        }
        if winners.contains(nil) {
            people.append(Person(id: nil, name: "Someone else", emoji: nil, color: theme.secondaryInk))
        }
        everyone = people
    }

    func person(_ id: UUID?) -> Person? {
        everyone.first { $0.id == id }
    }

    func color(for memberID: UUID?) -> Color {
        person(memberID)?.color ?? onlyColor
    }
}
