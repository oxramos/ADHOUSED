import ADHOUSEDCore
import SwiftData
import SwiftUI

/// Everything that can happen to a chore that isn't happening today.
struct NotTodayChoices: View {
    let item: ChoreItem
    let home: HouseholdSnapshot
    @Binding var isPickingDay: Bool
    @Binding var isMakingEasier: Bool
    let onFinish: () -> Void
    @State private var reason: PostponeReason?
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSession.self) private var session

    /// After this many moves it's time to ask whether the chore itself is the problem.
    private static let movesBeforeAsking = 3

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(spacing: 10) {
                ChoreGlyph(iconSymbol: item.chore.iconSymbol, color: theme.primaryInk, size: 22)
                SalientText(item.chore.title)
            }
            if item.chore.deferralCount >= Self.movesBeforeAsking {
                MakeItEasierCard(chore: item.chore, home: home, isOpen: $isMakingEasier, onFinish: onFinish)
            }
            ChipQuestion(
                question: "What's in the way? (optional)",
                answers: PostponeReason.allCases,
                selection: reason,
                title: \.rawValue,
                spokenTitle: \.rawValue,
                onAnswer: { reason = reason == $0 ? nil : $0 }
            )
            VStack(alignment: .leading, spacing: 8) {
                SectionHeading("When should it come back?")
                times
            }
        }
    }

    private var times: some View {
        VStack(spacing: 0) {
            ForEach(ReturnTime.choices(after: comesUpAt, household: home.household, now: home.now)) { time in
                Button {
                    postpone(until: time.date)
                } label: {
                    OptionRow(title: time.title, details: time.details, systemImage: time.systemImage)
                }
                .buttonStyle(.pressableRow)
                OptionDivider()
            }
            DayChoice(
                firstDay: firstDayToPick,
                household: home.household,
                now: home.now,
                isOpen: $isPickingDay,
                onChoose: postpone
            )
            if isUp {
                OptionDivider()
                Button {
                    session.skip(item.chore, in: modelContext)
                    onFinish()
                } label: {
                    OptionRow(title: "Skip this time", details: nextTurn, systemImage: "forward.end.fill")
                }
                .buttonStyle(.pressableRow)
            }
        }
        .padding(.vertical, 4)
        .adCard(padding: 0)
    }

    private func postpone(until date: Date) {
        session.postpone(item.chore, until: date, reason: reason, in: modelContext)
        onFinish()
    }

    // MARK: What makes sense

    /// Whether it's this chore's turn. One that was moved before still counts.
    private var isUp: Bool {
        item.freshness.isActionableToday || item.freshness.isOpenFlexiblePickup || item.freshness.isDeferredPastToday
    }

    /// Coming back sooner than that wouldn't change anything.
    private var comesUpAt: Date {
        isUp ? home.now : item.freshness.dueDate
    }

    private var firstDayToPick: Date {
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: comesUpAt)
        return calendar.date(byAdding: .day, value: 1, to: day) ?? day
    }

    private var nextTurn: String {
        "Next turn \(ChorePhrase.moment(item.chore.nextTurn(skippedAt: home.now), now: home.now))"
    }
}
