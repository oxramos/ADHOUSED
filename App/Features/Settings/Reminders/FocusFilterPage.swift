import ADHOUSEDCore
import SwiftUI
import UIKit

/// How to keep gentle reminders away while a Focus is on. iOS keeps this setting with the Focus, so it can only be explained here.
struct FocusFilterPage: View {
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.openURL) private var openURL

    var body: some View {
        SettingsForm {
            VStack(alignment: .leading, spacing: 6) {
                Text("Only what matters gets through")
                    .themeFont(.title, in: theme)
                    .foregroundStyle(theme.primaryInk)
                    .accessibilityAddTraits(.isHeader)
                Text("While you work or sleep, a Focus can hide gentle reminders and still let Sticky and Alarm chores reach you.")
                    .themeFont(.body, in: theme)
                    .foregroundStyle(theme.secondaryInk)
            }
            .fixedSize(horizontal: false, vertical: true)

            NumberedSteps(steps: [
                "Open iOS Settings, go back to its first page and choose Focus.",
                "Choose a Focus, such as Work. Scroll down and tap Add Filter.",
                "Choose ADHOUSED and decide which reminders may get through."
            ])

            Button("Open iOS Settings", action: openSettings)
                .buttonStyle(.ad(.primary, size: .large, expands: true))
        }
        .navigationTitle("Quieter during a Focus")
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
    }
}
