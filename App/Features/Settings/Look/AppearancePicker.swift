import ADHOUSEDCore
import SwiftUI

/// Light, dark, or whatever suits the theme or the iPhone, each shown in the colors it would give.
struct AppearancePicker: View {
    @Environment(ADHOUSEDPreferences.self) private var preferences

    var body: some View {
        SettingsSection("Appearance") {
            RowOrColumn(alignment: .top, spacing: 8) {
                ForEach(ColorSchemePreference.allCases) { option in
                    AppearanceTile(
                        option: option,
                        preset: preferences.themePreset,
                        isSelected: preferences.colorSchemePreference == option
                    ) {
                        choose(option)
                    }
                }
            }
        }
    }

    private func choose(_ option: ColorSchemePreference) {
        guard option != preferences.colorSchemePreference else { return }
        HapticsEngine.shared.playMechanicalTap()
        preferences.colorSchemePreference = option
    }
}

private struct AppearanceTile: View {
    let option: ColorSchemePreference
    let preset: ThemePreset
    let isSelected: Bool
    let choose: () -> Void
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let isLarge = dynamicTypeSize.isAccessibilitySize
        let layout = isLarge
            ? AnyLayout(HStackLayout(spacing: 16))
            : AnyLayout(VStackLayout(spacing: 6))
        Button(action: choose) {
            layout {
                picture.frame(width: isLarge ? 96 : nil)
                Text(option.title)
                    .themeFont(isSelected ? .captionStrong : .caption, in: theme)
                    .foregroundStyle(isSelected ? theme.primaryInk : theme.secondaryInk)
                    .multilineTextAlignment(isLarge ? .leading : .center)
            }
            .frame(maxWidth: .infinity, alignment: isLarge ? .leading : .center)
        }
        .buttonStyle(.pressableRow)
        .accessibilityLabel(option.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var picture: some View {
        ZStack {
            switch option {
            case .signature: AppearanceSample(preset: preset, isDark: preset.signatureIsDark ?? false)
            case .light: AppearanceSample(preset: preset, isDark: false)
            case .dark: AppearanceSample(preset: preset, isDark: true)
            case .system:
                AppearanceSample(preset: preset, isDark: false)
                AppearanceSample(preset: preset, isDark: true).clipShape(LowerRightHalf())
            }
        }
        .frame(height: 52)
        .clipShape(.rect(cornerRadius: 12))
        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(theme.hairline, lineWidth: 1) }
        .chosenMark(isSelected, cornerRadius: 12, showsCheckMark: false)
        .padding(5)
    }
}

/// A card and a button on the theme's background.
private struct AppearanceSample: View {
    private let theme: ADHOUSEDThemeTokens

    init(preset: ThemePreset, isDark: Bool) {
        theme = .resolve(preset: preset, colorScheme: isDark ? .dark : .light)
    }

    var body: some View {
        let radius = min(6, theme.cardCornerRadius / 3)
        VStack(alignment: .leading, spacing: 6) {
            RoundedRectangle(cornerRadius: radius)
                .fill(theme.cardSurface)
                .strokeBorder(theme.borderInk, lineWidth: 1)
                .frame(height: 16)
            RoundedRectangle(cornerRadius: min(4.5, theme.pillCornerRadius))
                .fill(theme.accentPrimary)
                .frame(width: 26, height: 9)
        }
        .padding(.horizontal, 9)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.canvasBackground)
    }
}

private struct LowerRightHalf: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}
