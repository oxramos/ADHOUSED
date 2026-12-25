#if os(iOS)
import SwiftUI

/// Says why there is no chore to show.
struct SnippetMessage: View {
    @Environment(\.adhousedTheme) private var theme
    let message: WidgetMessage

    var body: some View {
        HStack(spacing: 14) {
            WidgetMessageBadge(message: message, size: 52)
            VStack(alignment: .leading, spacing: 3) {
                Text(message.title)
                    .themeFont(.title, in: theme)
                    .foregroundStyle(theme.primaryInk)
                if let detail = message.detail {
                    Text(detail)
                        .themeFont(.body, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
#endif
