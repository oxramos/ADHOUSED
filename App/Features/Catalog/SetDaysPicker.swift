import ADHOUSEDCore
import SwiftUI

/// The days of the week a chore comes round, as seven toggles in the order the person's calendar starts the week.
/// One day always stays chosen.
struct SetDaysPicker: View {
    /// 1 (Sunday) to 7 (Saturday).
    @Binding var days: [Int]
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.calendar) private var calendar

    var body: some View {
        HStack(spacing: 4) {
            ForEach(week, id: \.self) { day in
                let isOn = days.contains(day)
                Button {
                    toggle(day)
                } label: {
                    Text(calendar.veryShortStandaloneWeekdaySymbols[day - 1])
                        .themeFont(.pillLabel, in: theme)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .foregroundStyle(isOn ? theme.onAccentPrimary : theme.primaryInk)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(isOn ? theme.accentPrimary : theme.canvasSecondary, in: theme.controlShape)
                        .overlay { theme.controlShape.strokeBorder(isOn ? .clear : theme.hairline, lineWidth: 1) }
                }
                .buttonStyle(.pressableRow)
                .accessibilityLabel(calendar.standaloneWeekdaySymbols[day - 1])
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Days of the week")
    }

    private var week: [Int] {
        (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 }
    }

    private func toggle(_ day: Int) {
        guard days != [day] else { return }
        HapticsEngine.shared.playMechanicalTap()
        withAnimation(.snappy) {
            days = days.contains(day) ? days.filter { $0 != day } : (days + [day]).sorted()
        }
    }
}
