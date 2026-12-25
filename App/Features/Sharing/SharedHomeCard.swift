import ADHOUSEDCore
import SwiftUI

/// Who this home is shared with, in one sentence, and the button that invites more people.
struct SharedHomeCard: View {
    /// Everyone iCloud knows about. Empty until it answered.
    let people: [SharedHomePerson]
    let isJoined: Bool
    let isPreparing: Bool
    let onInvite: () -> Void
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .themeFont(.title, in: theme)
                    .foregroundStyle(theme.primaryInk)
                Text(isWaiting
                    ? "The link is ready. People show up here once they open it on their iPhone."
                    : "What one of you changes shows up on every iPhone by itself.")
                    .themeFont(.body, in: theme)
                    .foregroundStyle(theme.secondaryInk)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            Button(action: onInvite) {
                InviteLabel(
                    title: isWaiting ? "Send the invitation" : "Invite someone else",
                    isPreparing: isPreparing,
                    ink: isWaiting ? theme.onAccentPrimary : theme.primaryInk
                )
            }
            .buttonStyle(.ad(isWaiting ? .primary : .secondary, size: isWaiting ? .large : .regular, expands: true))
        }
        .adCard(.focused)
    }

    /// Nobody opened the invitation yet.
    private var isWaiting: Bool {
        !isJoined && !people.isEmpty && others.isEmpty
    }

    private var others: [SharedHomePerson] {
        people.filter { !$0.isYou && $0.hasJoined }
    }

    private var title: String {
        if isWaiting { return "Nobody has joined yet" }
        if isJoined {
            let owner = people.first(where: \.isOwner)?.name
            return owner.map { "You joined \($0)'s home" } ?? "You joined this home"
        }
        let names = others.compactMap(\.name)
        if names.count == others.count, (1...2).contains(names.count) {
            return "You share this home with \(names.formatted())"
        }
        return others.isEmpty ? "You share this home" : "You share this home with \(others.count) people"
    }
}
