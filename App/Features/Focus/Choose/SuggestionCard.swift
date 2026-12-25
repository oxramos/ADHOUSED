import ADHOUSEDCore
import SwiftUI

/// The one chore being suggested, with the reason for it.
struct SuggestionCard: View {
    let item: ChoreItem
    let reason: String
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            RowOrColumn {
                FreshnessDial(iconSymbol: item.chore.iconSymbol, snapshot: item.freshness, size: 56)
                VStack(alignment: .leading, spacing: 3) {
                    SalientText(item.chore.title, style: .title)
                    MetaLine([ChorePhrase.duration(minutes: item.chore.estimatedMinutes), item.chore.room.title])
                }
            }
            Text(reason)
                .themeFont(.body, in: theme)
                .foregroundStyle(theme.primaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .adCard(.focused)
        .accessibilityElement(children: .combine)
    }
}
