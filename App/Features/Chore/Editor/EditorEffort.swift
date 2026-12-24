import ADHOUSEDCore
import SwiftUI

/// How much the chore takes out of someone, which isn't always the same as how long it takes.
struct EditorEffort: View {
    @Binding var effort: EnergyLevel
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("On a day with little energy, the check-in saves the bigger jobs for later.")
                .themeFont(.caption, in: theme)
                .foregroundStyle(theme.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
            ChoiceFlow {
                ForEach(EnergyLevel.allCases) { level in
                    ChoiceChip(level.label, systemImage: level.symbolName, isChosen: effort == level) { effort = level }
                }
            }
        }
        .padding(.horizontal, 16)
    }
}
