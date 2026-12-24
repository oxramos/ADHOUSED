import ADHOUSEDCore
import SwiftUI

/// The break that's on, and the way out of it.
struct ActiveBreakCard: View {
    let window: VacationBreakWindow
    let now: Date
    @Binding var choresWait: Bool
    let onEnd: () -> Void
    let onEdit: () -> Void
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            summary
            Divider().overlay(theme.hairline)
            ChoresWaitToggle(isOn: $choresWait)
            VStack(spacing: 4) {
                Button("End it now", action: onEnd)
                    .buttonStyle(.ad(.primary, size: .large, expands: true))
                Button("Change dates", action: onEdit)
                    .buttonStyle(.ad(.quiet, expands: true))
            }
        }
        .adCard(.focused)
    }

    private var summary: some View {
        HStack(alignment: .top, spacing: 14) {
            ChoreIconBadgeView(iconSymbol: window.iconSymbol, tint: theme.accentInk, size: 48)
            VStack(alignment: .leading, spacing: 4) {
                Text(window.title)
                    .themeFont(.title, in: theme)
                    .foregroundStyle(theme.primaryInk)
                Text(BreakPhrase.range(of: window, now: now))
                    .themeFont(.bodyStrong, in: theme)
                    .foregroundStyle(theme.primaryInk)
                Text("Reminders stay quiet until then.")
                    .themeFont(.caption, in: theme)
                    .foregroundStyle(theme.secondaryInk)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}
