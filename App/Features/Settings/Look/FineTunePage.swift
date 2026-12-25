import ADHOUSEDCore
import SwiftUI

/// Everything about the look besides its colors, with a picture that shows each change right away.
struct FineTunePage: View {
    @Environment(ADHOUSEDPreferences.self) private var preferences
    /// Goes up by one to show what a celebration looks like.
    @State private var celebrations = 0

    var body: some View {
        SettingsForm {
            TodayPicture(scale: 0.8, isCompact: true)
            ThisThemeSection()
            EveryThemeSection()
            FeedbackSection()
        }
        .overlay { CompletionCelebration(trigger: celebrations) }
        .navigationTitle("Fine-tune")
        .onChange(of: preferences.celebrationsEnabled) { _, isOn in
            if isOn { celebrations += 1 }
        }
        .onChange(of: preferences.hapticsEnabled) { _, isOn in
            if isOn { HapticsEngine.shared.playMechanicalTap() }
        }
    }
}

private struct ThisThemeSection: View {
    @Environment(ADHOUSEDPreferences.self) private var preferences

    var body: some View {
        @Bindable var preferences = preferences
        SettingsSection("This theme", note: "Every theme keeps its own font and corners.") {
            SettingsCard {
                SettingsPickerRow(
                    "Font",
                    selection: $preferences.currentOverrides.fontStyle,
                    options: ThemeFontOverride.allCases,
                    name: \.title
                )
                SettingsPickerRow(
                    "Corners",
                    selection: $preferences.currentOverrides.cornerStyle,
                    options: ThemeCornerOverride.allCases,
                    name: \.title
                )
            }
        }
    }
}

private struct EveryThemeSection: View {
    @Environment(ADHOUSEDPreferences.self) private var preferences

    var body: some View {
        @Bindable var preferences = preferences
        SettingsSection("All themes") {
            SettingsCard {
                SettingsPickerRow(
                    "Titles",
                    selection: $preferences.displayLetteringStyle,
                    options: DisplayLetteringStyle.allCases,
                    name: \.title
                )
                VStack(spacing: 0) {
                    SettingsPickerRow(
                        "Icons",
                        selection: $preferences.iconStylePreference,
                        options: IconStylePreference.allCases,
                        name: \.title
                    )
                    IconSamples()
                }
                SettingsToggleRow(
                    "Bold word starts",
                    detail: "Makes the first letters of each word stand out. Some people find that easier to read.",
                    isOn: $preferences.bionicReadingEnabled
                )
            }
        }
    }
}

/// A few icons on their badges, which the picture at the top doesn't have.
private struct IconSamples: View {
    @Environment(\.adhousedTheme) private var theme

    private static let symbols = ["dishwasher.fill", "shower.fill", "bed.double.fill", "leaf.fill", "trash.fill"]

    var body: some View {
        HStack(spacing: 10) {
            ForEach(Self.symbols, id: \.self) { symbol in
                ChoreIconBadgeView(iconSymbol: symbol, tint: theme.accentInk, size: 40)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 14)
    }
}

private struct FeedbackSection: View {
    @Environment(ADHOUSEDPreferences.self) private var preferences

    var body: some View {
        @Bindable var preferences = preferences
        SettingsSection("When something is done") {
            SettingsCard {
                SettingsToggleRow(
                    "Confetti",
                    detail: "A short burst for every finished chore. It stays away while Reduce Motion is on in iOS Settings.",
                    isOn: $preferences.celebrationsEnabled
                )
                SettingsToggleRow(
                    "Vibration",
                    detail: "A light tap for buttons, and a longer one for finished chores.",
                    isOn: $preferences.hapticsEnabled
                )
            }
        }
    }
}
