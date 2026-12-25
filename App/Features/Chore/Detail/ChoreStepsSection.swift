import ADHOUSEDCore
import SwiftUI

/// The first step large, because beginning is the hard part, and the rest as a numbered list.
struct ChoreStepsSection: View {
    let chore: ChoreTask
    let home: HouseholdSnapshot
    let addFirstStep: () -> Void
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        let steps = chore.timerSteps
        SettingsSection("How to start") {
            if let first = steps.first {
                VStack(spacing: 10) {
                    ChoreStepRow(number: 1, text: first, style: .sectionTitle)
                        .adCard(.tinted(theme.accentPrimary), padding: 0)
                    if steps.count > 1 {
                        SettingsCard {
                            ForEach(Array(steps.enumerated().dropFirst()), id: \.offset) { index, step in
                                ChoreStepRow(number: index + 1, text: step, style: .body)
                            }
                        }
                    }
                }
            } else {
                SettingsCard {
                    SettingsButtonRow(
                        "Add a first step",
                        detail: "Something tiny, like “Get the sponge”. It makes starting easier.",
                        systemImage: "figure.walk",
                        action: addFirstStep
                    )
                }
            }
            ChoreStepHelp(chore: chore, home: home)
        }
    }
}

private struct ChoreStepRow: View {
    let number: Int
    let text: String
    let style: ThemeTextStyle
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        RowOrColumn(alignment: .firstTextBaseline, columnSpacing: 4) {
            Text("\(number)")
                .themeFont(.sectionTitle, in: theme)
                .foregroundStyle(theme.accentInk)
                .monospacedDigit()
            SalientText(text, style: style)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(number). \(text)")
    }
}
