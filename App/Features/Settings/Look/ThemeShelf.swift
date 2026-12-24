import ADHOUSEDCore
import SwiftUI

/// One family of themes side by side, starting at the one in use.
struct ThemeShelf: View {
    private let family: ThemeFamily
    @State private var position: ScrollPosition
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(\.colorScheme) private var colorScheme

    init(family: ThemeFamily, startingAt preset: ThemePreset) {
        self.family = family
        position = preset.family == family
            ? ScrollPosition(id: preset, anchor: .center)
            : ScrollPosition(idType: ThemePreset.self)
    }

    var body: some View {
        SettingsSection(family.title) {
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(family.presets) { preset in
                        ThemeTile(
                            preset: preset,
                            theme: theme(of: preset),
                            isSelected: preset == preferences.themePreset
                        ) {
                            choose(preset)
                        }
                    }
                }
                .scrollTargetLayout()
            }
            .scrollPosition($position)
            .scrollTargetBehavior(.viewAligned)
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            // Room for the ring around the selected theme.
            .padding(.vertical, 6)
        }
    }

    /// The theme the way it would look if it were chosen now, including any colors of the person's own.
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

    private func choose(_ preset: ThemePreset) {
        guard preset != preferences.themePreset else { return }
        HapticsEngine.shared.playMechanicalTap()
        preferences.themePreset = preset
    }
}

/// A theme to tap: a picture of it with its name below.
private struct ThemeTile: View {
    let preset: ThemePreset
    let theme: ADHOUSEDThemeTokens
    let isSelected: Bool
    let choose: () -> Void
    @Environment(\.adhousedTheme) private var currentTheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // At accessibility text sizes the pictures grow as well, which gives long names room below them.
        let scale: CGFloat = dynamicTypeSize.isAccessibilitySize ? 1.25 : 0.68
        Button(action: choose) {
            VStack(alignment: .leading, spacing: 10) {
                picture(scale: scale)
                Text(preset.title)
                    .themeFont(isSelected ? .captionStrong : .caption, in: currentTheme)
                    .foregroundStyle(isSelected ? currentTheme.primaryInk : currentTheme.secondaryInk)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(width: ThemeCard.size.width * scale, alignment: .leading)
        }
        .buttonStyle(.pressableRow)
        .accessibilityLabel("\(preset.title). \(preset.subtitle)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func picture(scale: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        return Miniature(scale: scale) {
            ThemeCard(preset: preset).sampleTheme(theme)
        }
        .clipShape(shape)
        .overlay { shape.strokeBorder(theme.borderInk, lineWidth: 1) }
        .chosenMark(isSelected, cornerRadius: 18)
    }
}

/// What makes a theme itself: its lettering, background, card, button and the colors of freshness.
private struct ThemeCard: View {
    static let size = CGSize(width: 220, height: 212)

    let preset: ThemePreset
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HeroTitle(preset.shortLabel)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(height: 34)
            chore
            Spacer(minLength: 0)
            HStack {
                Button("Start") {}
                    .buttonStyle(.ad(.primary, size: .small))
                Spacer(minLength: 0)
                freshness
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 18)
        .padding(.bottom, 12)
        .frame(width: Self.size.width, height: Self.size.height)
        .background {
            theme.canvasBackground
            LinearGradient(
                colors: [theme.accentPrimary.opacity(theme.isDark ? 0.13 : 0.09), .clear],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    private var chore: some View {
        HStack(spacing: 10) {
            FreshnessDial(iconSymbol: "fork.knife", fill: 0, stage: .dueToday, size: 38)
            VStack(alignment: .leading, spacing: 1) {
                Text("Dishes")
                    .themeFont(.cardTitle, in: theme)
                    .foregroundStyle(theme.primaryInk)
                Text("Due today")
                    .themeFont(.caption, in: theme)
                    .foregroundStyle(theme.dueNowInk)
            }
            Spacer(minLength: 0)
            CheckCircle(isDone: false, color: theme.dueNowColor, size: 26)
        }
        .adCard(padding: 12, compact: true)
    }

    private var freshness: some View {
        // The same squared shapes as the theme's check marks.
        let isSquared = theme.isTerminalHUD || theme.usesHardOffsetShadow
        return HStack(spacing: 7) {
            ForEach([FreshnessStage.fresh, .warming, .dueToday], id: \.self) { stage in
                RoundedRectangle(cornerRadius: isSquared ? 4 : 7)
                    .fill(theme.color(for: stage))
                    .frame(width: 14, height: 14)
            }
        }
    }
}
