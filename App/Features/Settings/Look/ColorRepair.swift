import ADHOUSEDCore
import SwiftUI

extension ADHOUSEDThemeTokens {
    /// Whether all text has the contrast accessibility guidelines ask for, wherever it can appear.
    var isTextReadable: Bool {
        let surfaces = [cardSurface, cardElevatedSurface, canvasBackground].map(\.hexColor)
        return [primaryInk, secondaryInk].map(\.hexColor).allSatisfy { ink in
            surfaces.allSatisfy { ink.contrast(with: $0) >= ColorRepair.minimumContrast }
        }
    }
}

/// Changes someone's own colors as little as possible so that text can be read again.
struct ColorRepair {
    static let minimumContrast = 4.5

    let preset: ThemePreset
    /// Light, dark, or both when the app follows the iPhone. Own colors apply to both.
    let appearances: [ColorScheme]

    func isReadable(_ colors: ThemeColorOverrides) -> Bool {
        looks(with: colors).allSatisfy(\.isTextReadable)
    }

    func repaired(_ colors: ThemeColorOverrides) -> ThemeColorOverrides {
        for candidate in surfaceCandidates(for: colors) {
            if let repaired = withReadableText(candidate) { return repaired }
        }
        var plain = colors
        for role in [ThemeColorRole.background, .cards, .text] { plain[keyPath: role.custom] = nil }
        return plain
    }

    /// The colors with text that can be read on them, or `nil` if no text color would do.
    private func withReadableText(_ colors: ThemeColorOverrides) -> ThemeColorOverrides? {
        if isReadable(colors) { return colors }
        let looks = looks(with: colors)
        guard let text = looks.first?.primaryInk.hexColor else { return nil }
        let surfaces = looks
            .flatMap { [$0.cardSurface, $0.cardElevatedSurface, $0.canvasBackground] }
            .map(\.hexColor)
        // Quieter text is mixed from this color and the cards, so the color itself may have to do better than the minimum.
        for contrast in [Self.minimumContrast, 7, 11, 21] {
            var candidate = colors
            candidate.primaryInkHex = text.readable(on: surfaces, minimumContrast: contrast).hexString
            if isReadable(candidate) { return candidate }
        }
        return nil
    }

    /// Backgrounds and cards to try, from no change at all to a big one.
    private func surfaceCandidates(for colors: ThemeColorOverrides) -> [ThemeColorOverrides] {
        guard let look = looks(with: colors).first else { return [] }
        let card = look.cardSurface.hexColor
        let background = look.canvasBackground.hexColor
        func changed(background: HexColor, card: HexColor? = nil) -> ThemeColorOverrides {
            var changed = colors
            changed.canvasBackgroundHex = background.hexString
            if let card { changed.cardSurfaceHex = card.hexString }
            return changed
        }

        var candidates = [colors]
        if colors.canvasBackgroundHex == nil {
            // Own cards may suit only the light or only the dark version of the theme.
            candidates += [false, true].map {
                changed(background: ADHOUSEDThemeTokens.resolveBase(preset: preset, isDark: $0).canvasBackground.hexColor)
            }
        }
        // No text can be read on both a light background and dark cards, so the background moves toward the cards.
        candidates += stride(from: 0.1, through: 0.9, by: 0.1).map {
            changed(background: background.mixed(with: card, amount: $0))
        }
        // Halfway between light and dark, quieter text is hard to read in any color.
        let closeToCard = background.mixed(with: card, amount: 0.9)
        candidates += stride(from: 0.05, through: 1, by: 0.05).flatMap { amount in
            [HexColor.white, .black].map { target in
                changed(
                    background: closeToCard.mixed(with: target, amount: amount),
                    card: card.mixed(with: target, amount: amount)
                )
            }
        }
        return candidates
    }

    private func looks(with colors: ThemeColorOverrides) -> [ADHOUSEDThemeTokens] {
        appearances.map { appearance in
            var look = ADHOUSEDThemeTokens.resolveBase(preset: preset, isDark: appearance == .dark)
            look.apply(overrides: colors)
            return look
        }
    }
}
