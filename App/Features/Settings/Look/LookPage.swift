import ADHOUSEDCore
import SwiftUI

/// The themes, shown on a small Today screen before anything has to be decided. A tap applies one right away.
struct LookPage: View {
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        SettingsForm {
            preview
            AppearancePicker()
            ForEach(ThemeFamily.allCases) { family in
                ThemeShelf(family: family, startingAt: preferences.themePreset)
            }
            LookDetailsSection()
        }
        .navigationTitle(SettingsPage.look.title)
    }

    private var preview: some View {
        VStack(spacing: 14) {
            TodayPicture()
            VStack(spacing: 3) {
                Text(theme.preset.title)
                    .themeFont(.cardTitle, in: theme)
                    .foregroundStyle(theme.primaryInk)
                Text(theme.preset.subtitle)
                    .themeFont(.caption, in: theme)
                    .foregroundStyle(theme.secondaryInk)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .contentTransition(.opacity)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// The way to everything about the look that isn't a theme.
private struct LookDetailsSection: View {
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(\.adhousedTheme) private var theme
    @State private var appIcon = AppIconChoice.original

    var body: some View {
        let hasOwnColors = preferences.currentOverrides.hasCustomColors
        let isReadable = theme.isTextReadable
        SettingsSection("Make it yours") {
            SettingsCard {
                SettingsLinkRow("Fine-tune", detail: "Lettering, corners, icons and motion", to: .fineTune)
                SettingsLinkRow(
                    "Colors",
                    value: hasOwnColors ? "Your own" : "Match theme",
                    detail: isReadable ? nil : "Some text is hard to read",
                    needsAttention: !isReadable,
                    to: .colors
                )
                SettingsLinkRow("App icon", value: appIcon.title, to: .appIcon)
            }
        }
        .onAppear { appIcon = .current }
    }
}
