import ADHOUSEDCore
import SwiftUI

/// A break that hasn't started yet. Tapping it opens the editor.
struct BreakRow: View {
    let window: VacationBreakWindow
    let now: Date
    let onEdit: () -> Void
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        Button(action: onEdit) {
            HStack(spacing: 14) {
                ChoreIconBadgeView(iconSymbol: window.iconSymbol, tint: theme.accentInk, size: 40)
                VStack(alignment: .leading, spacing: 3) {
                    Text(window.title)
                        .themeFont(.cardTitle, in: theme)
                        .foregroundStyle(theme.primaryInk)
                    Text(BreakPhrase.range(of: window, now: now))
                        .themeFont(.caption, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                    if !window.freezeChoreDecay {
                        Text("Chores keep fading")
                            .themeFont(.caption, in: theme)
                            .foregroundStyle(theme.secondaryInk)
                    }
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.forward")
                    .imageScale(.small)
                    .foregroundStyle(theme.secondaryInk)
                    .accessibilityHidden(true)
            }
            .adCard(padding: 14, compact: true)
        }
        .buttonStyle(.pressableRow)
        .accessibilityHint("Opens its dates")
    }
}
