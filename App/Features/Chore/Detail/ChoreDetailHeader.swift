import ADHOUSEDCore
import SwiftUI

/// Which chore this is and how it stands: "Ready since Tuesday · every 3 days".
struct ChoreDetailHeader: View {
    let item: ChoreItem
    let home: HouseholdSnapshot
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        RowOrColumn(spacing: 16, columnSpacing: 14) {
            FreshnessDial(iconSymbol: item.chore.iconSymbol, snapshot: item.freshness, size: 76)
            VStack(alignment: .leading, spacing: 5) {
                SalientText(item.chore.title, style: .title)
                Text("\(status) · \(rhythm)")
                    .themeFont(.body, in: theme)
                    .foregroundStyle(theme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
                ChoreOwnerLine(chore: item.chore, home: home)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var status: Text {
        let isDue = item.freshness.isActionableToday && !item.isSettling
        let words = item.isSettling
            ? "Done"
            : ChorePhrase.due(for: item.chore, freshness: item.freshness, now: home.now)
        return Text(words)
            .foregroundStyle(isDue ? theme.ink(for: item.freshness.stage) : theme.secondaryInk)
            .fontWeight(.semibold)
    }

    private var rhythm: String {
        let chore = item.chore
        guard chore.isFlexibleWhenAble else { return ChorePhrase.schedule(for: chore).midSentence }
        return "about \(ChorePhrase.interval(unit: chore.intervalUnit, count: chore.intervalCount).midSentence)"
    }
}

/// Whose job it is, in homes with more than one person. Nothing when anyone can do it.
private struct ChoreOwnerLine: View {
    let chore: ChoreTask
    let home: HouseholdSnapshot
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        if home.isShared, let person = home.member(chore.responsibleMemberID(at: home.now)) {
            HStack(spacing: 8) {
                MemberAvatar(member: person, size: 26)
                    .accessibilityHidden(true)
                Text(sentence(about: person))
                    .themeFont(.subheadlineStrong, in: theme)
                    .foregroundStyle(theme.primaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 2)
        }
    }

    private func sentence(about person: HouseholdMember) -> String {
        let isMe = person.id == home.activeMember?.id
        if chore.isClaimed(by: person.id, at: home.now) {
            return isMe ? "You're taking this one" : "\(person.displayName) is taking this one"
        }
        if chore.assignmentMode == .alternating {
            return isMe ? "It's your turn" : "It's \(person.displayName)'s turn"
        }
        return isMe ? "This one is yours" : "This one is \(person.displayName)'s"
    }
}
