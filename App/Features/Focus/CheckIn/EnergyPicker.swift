import ADHOUSEDCore
import SwiftUI

/// Three big answers to "How much do you have in you today?".
struct EnergyPicker: View {
    @Binding var energy: DailyCapacity.Energy
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let isLarge = dynamicTypeSize.isAccessibilitySize
        let layout = isLarge ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        layout {
            ForEach(DailyCapacity.Energy.allCases) { option in
                EnergyOption(energy: option, isSelected: option == energy, isWide: isLarge) {
                    HapticsEngine.shared.playMechanicalTap()
                    energy = option
                }
            }
        }
        // Side by side, all three are as tall as the one with the most text.
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct EnergyOption: View {
    let energy: DailyCapacity.Energy
    let isSelected: Bool
    let isWide: Bool
    let action: () -> Void
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        let layout = isWide
            ? AnyLayout(HStackLayout(alignment: .center, spacing: 14))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
        Button(action: action) {
            layout {
                Image(systemName: energy.symbol)
                    .font(.system(size: 26, weight: .medium))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(theme.accentInk)
                    .frame(height: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(energy.title)
                        .themeFont(.cardTitle, in: theme)
                        .foregroundStyle(theme.primaryInk)
                    Text(energy.offer)
                        .themeFont(.caption, in: theme)
                        .foregroundStyle(theme.secondaryInk)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .adCard(isSelected ? .tinted(theme.accentPrimary) : .normal, padding: 12, compact: true)
            .overlay(alignment: .topTrailing) { if isSelected { checkMark } }
        }
        .buttonStyle(.pressableRow)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var checkMark: some View {
        Image(systemName: "checkmark.circle.fill")
            .font(.system(size: 20))
            .foregroundStyle(theme.accentInk)
            .padding(10)
            .accessibilityHidden(true)
    }
}

private extension DailyCapacity.Energy {
    var symbol: String {
        switch self {
        case .low: "cloud.fill"
        case .medium: "cloud.sun.fill"
        case .high: "sun.max.fill"
        }
    }

    var offer: String {
        switch self {
        case .low: "Only the easy ones"
        case .medium: "The usual, no big jobs"
        case .high: "Big jobs too"
        }
    }
}
