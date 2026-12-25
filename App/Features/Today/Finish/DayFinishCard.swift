import ADHOUSEDCore
import SwiftUI

/// The end of the list: a kind word, what tomorrow looks like and, only for those who want it, a head start on it.
struct DayFinishCard: View {
    let hasDoneSomething: Bool
    let tomorrow: TomorrowPreview
    let date: Date
    let onStartAhead: (ChoreItem) -> Void
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        let words = DayFinishWords(hasDoneSomething: hasDoneSomething, on: date)
        VStack(spacing: 16) {
            if hasDoneSomething {
                CheckCircle(isDone: true, size: 60)
            } else {
                Image(systemName: "cup.and.saucer.fill")
                    .font(.system(size: 40, weight: .medium))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(theme.accentInk)
                    .accessibilityHidden(true)
            }
            VStack(spacing: 6) {
                Text(words.title)
                    .themeFont(.title, in: theme)
                    .foregroundStyle(theme.primaryInk)
                    .accessibilityAddTraits(.isHeader)
                Text(words.message)
                    .themeFont(.body, in: theme)
                    .foregroundStyle(theme.secondaryInk)
            }
            VStack(spacing: 2) {
                Text(tomorrow.sentence)
                    .themeFont(.subheadlineStrong, in: theme)
                    .foregroundStyle(theme.primaryInk)
                if let headStart = tomorrow.headStart {
                    Button("Do one from tomorrow") { onStartAhead(headStart) }
                        .buttonStyle(.ad(.quiet, size: .small))
                        .accessibilityHint("Suggests \(headStart.chore.title)")
                }
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .adCard(hasDoneSomething ? .tinted(theme.freshColor) : .normal)
    }
}

/// Changes from day to day, so it doesn't turn into something nobody reads.
struct DayFinishWords {
    let title: String
    let message: String

    init(hasDoneSomething: Bool, on date: Date, calendar: Calendar = .current) {
        let words = hasDoneSomething ? Self.afterChores : Self.withoutChores
        let day = calendar.ordinality(of: .day, in: .era, for: date) ?? 0
        (title, message) = words[day % words.count]
    }

    private static let afterChores = [
        ("That's everything for today", "The rest of the day is yours."),
        ("You're done for today", "Nicely done. Take a moment to enjoy it."),
        ("That was the last one", "Time for something you like.")
    ]

    private static let withoutChores = [
        ("A quiet day", "Nothing on your list today."),
        ("Nothing for you today", "Enjoy the time off."),
        ("A day off from chores", "Nothing is waiting for you.")
    ]
}
