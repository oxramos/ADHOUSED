import ADHOUSEDCore
import SwiftUI

/// Someone who can open this home on their own iPhone.
struct SharedPersonRow: View {
    let person: SharedHomePerson
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: person.hasJoined ? "person.crop.circle.fill" : "person.crop.circle.badge.clock")
                .font(.system(size: 28))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(theme.accentInk)
                .frame(width: 36)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(person.isYou ? "You" : person.name ?? "Someone")
                    .themeFont(.bodyStrong, in: theme)
                    .foregroundStyle(theme.primaryInk)
                Text(detail)
                    .themeFont(.caption, in: theme)
                    .foregroundStyle(theme.secondaryInk)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .adCard(padding: 12, compact: true)
        .accessibilityElement(children: .combine)
    }

    private var detail: String {
        if person.isOwner {
            return person.isYou ? "The home lives in your iCloud" : "The home lives in their iCloud"
        }
        guard person.hasJoined else { return "Hasn't opened the invitation yet" }
        return person.isYou || person.name != nil ? "Joined" : "Joined. iCloud doesn't say who it is."
    }
}
