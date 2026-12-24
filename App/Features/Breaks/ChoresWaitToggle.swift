import ADHOUSEDCore
import SwiftUI

/// The one choice a break has: whether chores keep fading in the meantime.
struct ChoresWaitToggle: View {
    @Binding var isOn: Bool
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Chores wait too")
                    .themeFont(.bodyStrong, in: theme)
                    .foregroundStyle(theme.primaryInk)
                Text(isOn
                    ? "Nothing gets less fresh while you're away."
                    : "Reminders stop, but chores keep fading as usual.")
                    .themeFont(.caption, in: theme)
                    .foregroundStyle(theme.secondaryInk)
            }
        }
        .tint(theme.accentPrimary)
    }
}
