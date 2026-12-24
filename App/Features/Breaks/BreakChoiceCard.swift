import ADHOUSEDCore
import SwiftUI

/// One ready-made break with the dates it would really cover.
struct BreakChoiceCard: View {
    let title: String
    let iconSymbol: String
    let dates: String
    let action: () -> Void
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                ChoreIconBadgeView(iconSymbol: iconSymbol, tint: theme.accentInk, size: 38)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .themeFont(.cardTitle, in: theme)
                        .foregroundStyle(theme.primaryInk)
                    Text(dates)
                        .themeFont(.caption, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .adCard(padding: 14, compact: true)
        }
        .buttonStyle(.pressableRow)
    }
}
