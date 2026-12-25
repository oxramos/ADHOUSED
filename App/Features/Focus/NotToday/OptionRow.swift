import ADHOUSEDCore
import SwiftUI

/// One thing to choose in a sheet, with what it means exactly beside it, or below when there isn't enough room.
struct OptionRow: View {
    let title: String
    var details: String?
    let systemImage: String
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(theme.accentInk)
                .frame(width: 26)
                .accessibilityHidden(true)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    titleText.lineLimit(1)
                    Spacer(minLength: 0)
                    detailsText.lineLimit(1)
                }
                VStack(alignment: .leading, spacing: 2) {
                    titleText
                    detailsText
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .frame(minHeight: 50)
        .contentShape(Rectangle())
    }

    private var titleText: some View {
        Text(title)
            .themeFont(.bodyStrong, in: theme)
            .foregroundStyle(theme.primaryInk)
    }

    @ViewBuilder
    private var detailsText: some View {
        if let details {
            Text(details)
                .themeFont(.body, in: theme)
                .foregroundStyle(theme.secondaryInk)
        }
    }
}
