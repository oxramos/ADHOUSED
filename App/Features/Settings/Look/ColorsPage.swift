import ADHOUSEDCore
import SwiftUI

/// Someone's own colors for the theme in use, with a picture that stays in sight while they're picked.
struct ColorsPage: View {
    @Environment(AppSession.self) private var session
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Large text needs the whole screen, so there the picture scrolls away with the rest.
        let isLarge = dynamicTypeSize.isAccessibilitySize
        SettingsForm {
            if isLarge { picture }
            contrastNotice
            colorsSection
        }
        .sampleTheme(controlTheme)
        .safeAreaBar(edge: .top, spacing: 0) {
            if !isLarge { picture.padding(.vertical, 8) }
        }
        .animation(.snappy, value: theme.isTextReadable)
        .navigationTitle("Colors")
    }

    private var picture: some View {
        TodayPicture(scale: 0.62, isCompact: true)
    }

    /// What the controls are drawn in: the look people make here, or the theme's own colors while text can't be read in
    /// it. That way nobody ends up with a screen they can't find their way back from.
    private var controlTheme: ADHOUSEDThemeTokens {
        guard !theme.isTextReadable else { return theme }
        var plain = preferences.currentOverrides
        plain.removeCustomColors()
        return .resolve(preset: theme.preset, colorScheme: theme.isDark ? .dark : .light, overrides: plain)
    }

    // MARK: - Contrast

    @ViewBuilder
    private var contrastNotice: some View {
        if !theme.isTextReadable {
            ContrastNotice(
                title: "Some text is hard to read",
                message: "It's too close in color to what's behind it.",
                onFix: makeReadable
            )
        } else if let appearance = unreadableAppearance {
            let mode = appearance == .dark ? "dark" : "light"
            ContrastNotice(
                title: "Hard to read in \(mode) mode",
                message: "Your iPhone switches between light and dark, and these colors only suit one of them.",
                onFix: makeReadable
            )
        }
    }

    /// Light, dark, or both when the app follows the iPhone.
    private var appearances: [ColorScheme] {
        guard let isDark = preferences.fixedAppearanceIsDark else { return [.light, .dark] }
        return [isDark ? .dark : .light]
    }

    private var unreadableAppearance: ColorScheme? {
        appearances.first { appearance in
            !ColorRepair(preset: theme.preset, appearances: [appearance]).isReadable(preferences.currentOverrides)
        }
    }

    private func makeReadable() {
        let repair = ColorRepair(preset: theme.preset, appearances: appearances)
        change("Text made readable", systemImage: "textformat.size") { $0 = repair.repaired($0) }
    }

    // MARK: - Colors

    private var colorsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SettingsCard {
                ForEach(ThemeColorRole.allCases) { role in
                    ColorRow(
                        role: role,
                        color: binding(for: role),
                        isCustom: preferences.currentOverrides[keyPath: role.custom] != nil
                    ) {
                        change("\(role.title) color reset", systemImage: "arrow.uturn.backward") {
                            $0[keyPath: role.custom] = nil
                        }
                    }
                }
            }
            SettingsNote("Every theme keeps its own colors.")
            if preferences.currentOverrides.hasCustomColors {
                Button("Use the theme's colors") {
                    change("Colors reset", systemImage: "arrow.uturn.backward") { $0.removeCustomColors() }
                }
                .buttonStyle(.ad(.quiet, expands: true))
            }
        }
    }

    private func binding(for role: ThemeColorRole) -> Binding<Color> {
        Binding {
            theme[keyPath: role.shown]
        } set: { color in
            preferences.currentOverrides[keyPath: role.custom] = color.toHexString()
        }
    }

    /// Makes a change that can be taken back. Picking a color doesn't need this: it's just as easy to pick another one.
    private func change(_ message: String, systemImage: String, _ edit: (inout ThemeColorOverrides) -> Void) {
        let preferences = preferences
        let preset = preferences.themePreset
        let before = preferences.currentOverrides
        HapticsEngine.shared.playMechanicalTap()
        withAnimation(.snappy) { edit(&preferences.currentOverrides) }
        session.offerUndo(message, systemImage: systemImage) {
            preferences.setColorOverrides(before, for: preset)
        }
    }
}

private struct ContrastNotice: View {
    let title: String
    let message: String
    let onFix: () -> Void

    var body: some View {
        NoticeCard(systemImage: "eye.trianglebadge.exclamationmark.fill", title: title, message: message) {
            Button("Make text readable", action: onFix)
                .buttonStyle(.ad(.primary, size: .small))
        }
    }
}

private struct ColorRow: View {
    let role: ThemeColorRole
    @Binding var color: Color
    let isCustom: Bool
    let onReset: () -> Void
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        SettingsControlRow(role.title, detail: role.detail) {
            if isCustom {
                Button(action: onReset) {
                    Image(systemName: "arrow.uturn.backward")
                        .themeFont(.bodyStrong, in: theme)
                        .foregroundStyle(theme.accentInk)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Use the theme's color for \(role.title.lowercased())")
            }
            ColorPicker(role.title, selection: $color, supportsOpacity: false)
                .labelsHidden()
                .accessibilityHint(role.detail ?? "")
        }
    }
}
