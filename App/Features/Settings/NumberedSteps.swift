import ADHOUSEDCore
import SwiftUI

/// Instructions for something that's set up outside the app.
struct NumberedSteps: View {
    let steps: [String]
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        SettingsCard {
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                RowOrColumn(alignment: .firstTextBaseline, columnSpacing: 4) {
                    Text("\(index + 1)")
                        .themeFont(.sectionTitle, in: theme)
                        .foregroundStyle(theme.accentInk)
                        .monospacedDigit()
                    Text(step)
                        .themeFont(.body, in: theme)
                        .foregroundStyle(theme.primaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(16)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Step \(index + 1). \(step)")
            }
        }
    }
}
