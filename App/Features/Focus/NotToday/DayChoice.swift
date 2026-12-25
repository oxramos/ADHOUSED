import ADHOUSEDCore
import SwiftUI

/// "Pick a day": a row that opens into a calendar.
struct DayChoice: View {
    /// The first day that can be picked.
    let firstDay: Date
    let household: Household?
    let now: Date
    @Binding var isOpen: Bool
    let onChoose: (Date) -> Void
    @State private var pickedDay: Date?
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(.snappy) { isOpen.toggle() }
            } label: {
                HStack(spacing: 0) {
                    OptionRow(title: "Pick a day", systemImage: "calendar.badge.plus")
                    Image(systemName: "chevron.down")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(theme.secondaryInk)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                        .padding(.trailing, 16)
                        .accessibilityHidden(true)
                }
            }
            .buttonStyle(.pressableRow)
            .accessibilityValue(isOpen ? "Expanded" : "Collapsed")
            .accessibilityHint(isOpen ? "Closes the calendar" : "Opens a calendar")
            if isOpen {
                calendar.transition(.opacity)
            }
        }
    }

    private var calendar: some View {
        let returnsAt = ReturnTime.wakingTime(on: pickedDay ?? firstDay, household: household)
        let lastDay = firstDay.addingTimeInterval(366 * 86_400)
        return VStack(spacing: 8) {
            DatePicker(
                "Day it comes back",
                selection: Binding { pickedDay ?? firstDay } set: { pickedDay = $0 },
                in: firstDay...lastDay,
                displayedComponents: .date
            )
            .datePickerStyle(.graphical)
            .labelsHidden()
            Button("Bring it back \(ChorePhrase.moment(returnsAt, now: now))") { onChoose(returnsAt) }
                .buttonStyle(.ad(.primary, expands: true))
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 14)
    }
}
