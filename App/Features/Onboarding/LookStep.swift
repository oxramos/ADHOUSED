import ADHOUSEDCore
import SwiftUI

/// Six looks to try on. A tap changes the whole app right away, this screen included.
struct LookStep: View {
    let onFinish: () -> Void
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        OnboardingPage(
            step: .look,
            title: "Make it yours",
            message: "Tap one to try it on. There are more in Settings, and colors you can mix yourself.",
            main: OnboardingAction(title: "Show me my first chore", perform: onFinish)
        ) {
            CardGrid(ThemePreset.recommendedPresets) { preset in
                ThemeChoice(
                    preset: preset,
                    sample: theme(of: preset),
                    isChosen: preset == preferences.themePreset
                ) {
                    HapticsEngine.shared.playMechanicalTap()
                    withAnimation(.smooth) { preferences.themePreset = preset }
                }
            }
        }
    }

    /// The theme the way it would look if it were chosen now. Someone who starts over may have changed its colors.
    private func theme(of preset: ThemePreset) -> ADHOUSEDThemeTokens {
        .resolve(
            preset: preset,
            colorScheme: ADHOUSEDThemeTokens.effectiveColorScheme(
                preset: preset,
                preference: preferences.colorSchemePreference,
                systemColorScheme: colorScheme
            ),
            overrides: preferences.colorOverrides(for: preset)
        )
    }
}

/// A chore the way it looks in one of the themes.
private struct ThemeChoice: View {
    let preset: ThemePreset
    let sample: ADHOUSEDThemeTokens
    let isChosen: Bool
    let onChoose: () -> Void
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        Button(action: onChoose) {
            VStack(alignment: .leading, spacing: 10) {
                ThemeSample()
                    .sampleTheme(sample)
                    .clipShape(.rect(cornerRadius: 22, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(theme.hairline) }
                    .chosenMark(isChosen, cornerRadius: 22)
                    .accessibilityHidden(true)
                Text(preset.title)
                    .themeFont(.captionStrong, in: theme)
                    .foregroundStyle(theme.primaryInk)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(6)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .buttonStyle(.pressableRow)
        .accessibilityLabel("\(preset.title). \(preset.subtitle)")
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

/// A piece of Today, made of the same parts as the real thing, in whatever theme is around it.
private struct ThemeSample: View {
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HeroTitle("Today").lineLimit(1).minimumScaleFactor(0.6)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    FreshnessDial(iconSymbol: "fork.knife", fill: 0, stage: .dueToday, size: 36)
                    Spacer(minLength: 4)
                    CheckCircle(isDone: false, color: theme.dueNowColor, size: 24)
                }
                Text("Dishes")
                    .themeFont(.cardTitle, in: theme)
                    .foregroundStyle(theme.primaryInk)
                    .lineLimit(1)
                FreshnessMeter(fill: 0.8, stage: .fresh)
            }
            .adCard(padding: 11, compact: true)
            .padding(.bottom, 4)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { ThemedCanvas() }
        // A picture of the app, so its text doesn't grow with the text around it.
        .dynamicTypeSize(.large)
    }
}
