import ADHOUSEDCore
import SwiftUI

/// A chore from the catalog. Tap it to pick it, unless the home already has it.
struct CatalogRow: View {
    let template: StarterChoreTemplate
    var standing = CatalogStandings.Standing.available
    let isPicked: Bool
    @Binding var weekdays: [Int]
    let onToggle: () -> Void
    var onBringBack: (ChoreTask) -> Void = { _ in }
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch standing {
            case .available:
                Button(action: onToggle) {
                    line { pickMark }
                }
                .buttonStyle(.pressableRow)
                .accessibilityLabel(spokenSummary)
                .accessibilityAddTraits(isPicked ? .isSelected : [])
                if isPicked, template.scheduleMode == .fixedCalendar {
                    SetDaysPicker(days: $weekdays)
                        .padding([.horizontal, .bottom], 12)
                }
            case .added:
                line { StatusLabel("Added", systemImage: "checkmark") }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(template.title), already in your home")
            case .archived(let chore):
                line {
                    Button("Bring back") { onBringBack(chore) }
                        .buttonStyle(.ad(.secondary, size: .small))
                        .accessibilityLabel("Bring back \(template.title)")
                }
            }
        }
        .adCard(padding: 0, compact: true)
    }

    private func line(@ViewBuilder accessory: () -> some View) -> some View {
        RowOrColumn(columnSpacing: 6) {
            // At the largest sizes every point of width goes to the words.
            if !dynamicTypeSize.isAccessibilitySize {
                ChoreIconBadgeView(iconSymbol: template.iconSymbol, tint: theme.roomInk(for: template.room), size: 40)
            }
            VStack(alignment: .leading, spacing: 3) {
                SalientText(template.title, style: .bodyStrong, color: isAdded ? theme.secondaryInk : nil)
                MetaLine([rhythm, ChorePhrase.duration(minutes: template.estimatedMinutes)])
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            accessory()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(minHeight: 62)
    }

    private var pickMark: some View {
        Image(systemName: isPicked ? "checkmark.circle.fill" : "plus.circle")
            .font(.system(size: 25, weight: .medium))
            .foregroundStyle(isPicked ? theme.accentPrimary : theme.accentInk)
            .contentTransition(.symbolEffect(.replace))
            .frame(minWidth: 30)
    }

    private var isAdded: Bool {
        if case .added = standing { true } else { false }
    }

    private var rhythm: String {
        template.scheduleMode == .fixedCalendar ? ChorePhrase.weekdays(weekdays) : template.cadenceTag
    }

    private var spokenSummary: String {
        [template.title, rhythm, ChorePhrase.spokenDuration(minutes: template.estimatedMinutes)].joined(separator: ", ")
    }
}
