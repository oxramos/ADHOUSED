import ADHOUSEDCore
import SwiftUI

/// The line under a chore's title: when it's due, how long it takes, where, and whose turn it is.
struct ChoreFacts: View {
    let item: ChoreItem
    let home: HouseholdSnapshot
    var showsRoom = true
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        text
            .themeFont(.caption, in: theme)
            .foregroundStyle(theme.secondaryInk)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(spoken)
    }

    /// One `Text`, so it wraps like a sentence at large text sizes.
    private var text: Text {
        let status = Text(due).foregroundStyle(statusColor).fontWeight(.semibold)
        let rest = facts.joined(separator: " · ")
        return rest.isEmpty ? status : Text("\(status) · \(rest)")
    }

    private var due: String {
        item.isSettling ? "Done" : ChorePhrase.due(for: item.chore, freshness: item.freshness, now: home.now)
    }

    private var facts: [String] {
        [
            ChorePhrase.duration(minutes: item.chore.estimatedMinutes),
            showsRoom ? item.chore.room.title : nil,
            owner
        ].compactMap { $0 }
    }

    /// Whose job it is, when that isn't obvious.
    private var owner: String? {
        guard home.isShared, let member = home.member(item.chore.responsibleMemberID(at: home.now)) else { return nil }
        return member.id == home.activeMember?.id ? "Yours" : member.displayName
    }

    private var statusColor: Color {
        item.isSettling ? theme.freshInk : (item.freshness.isActionableToday ? theme.ink(for: item.freshness.stage) : theme.secondaryInk)
    }

    private var spoken: String {
        var parts = [due, ChorePhrase.spokenDuration(minutes: item.chore.estimatedMinutes)]
        if showsRoom { parts.append(item.chore.room.title) }
        if let owner { parts.append(owner == "Yours" ? "your turn" : "\(owner)'s turn") }
        return parts.joined(separator: ", ")
    }
}
