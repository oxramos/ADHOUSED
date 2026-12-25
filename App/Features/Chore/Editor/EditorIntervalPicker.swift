import ADHOUSEDCore
import SwiftUI

/// "Every 2 weeks": one tap for the usual rhythms, a stepper and a unit for all the others.
struct EditorIntervalPicker: View {
    @Binding var interval: ChoreInterval
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ChoiceFlow {
                ForEach(ChoreInterval.common, id: \.self) { choice in
                    ChoiceChip(choice.title, isChosen: interval == choice) { interval = choice }
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    count.fixedSize()
                    unit
                }
                VStack(alignment: .leading, spacing: 6) {
                    count
                    unit
                }
            }
        }
    }

    private var count: some View {
        Stepper(value: $interval.count.animation(.snappy), in: ChoreInterval.counts(for: interval.unit)) {
            Text("Every \(interval.count)")
                .themeFont(.bodyStrong, in: theme)
                .foregroundStyle(theme.primaryInk)
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(interval.count)))
        }
        .accessibilityLabel(interval.title)
    }

    private var unit: some View {
        Menu {
            Picker("Days, weeks or months", selection: chosenUnit) {
                ForEach(IntervalUnit.allCases, id: \.self) { unit in
                    Text(unit.pluralLabel.capitalized).tag(unit)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Chip(unitName, showsMenuIndicator: true)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .accessibilityLabel("Days, weeks or months")
        .accessibilityValue(unitName)
    }

    private var unitName: String {
        interval.count == 1 ? interval.unit.singularLabel : interval.unit.pluralLabel
    }

    private var chosenUnit: Binding<IntervalUnit> {
        Binding { interval.unit } set: { interval = interval.with($0) }
    }
}
