import ADHOUSEDCore
import SwiftUI

extension View {
    /// Draws a ring around a picture that's been chosen, with a check mark on its corner so it doesn't take color to see.
    func chosenMark(_ isChosen: Bool, cornerRadius: CGFloat, showsCheckMark: Bool = true) -> some View {
        modifier(ChosenMark(isChosen: isChosen, cornerRadius: cornerRadius, showsCheckMark: showsCheckMark))
    }
}

private struct ChosenMark: ViewModifier {
    let isChosen: Bool
    let cornerRadius: CGFloat
    let showsCheckMark: Bool
    @Environment(\.adhousedTheme) private var theme

    private static let gap: CGFloat = 5

    func body(content: Content) -> some View {
        content
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius + Self.gap, style: .continuous)
                    .strokeBorder(theme.accentInk, lineWidth: 2.5)
                    .padding(-Self.gap)
                    .opacity(isChosen ? 1 : 0)
            }
            .overlay(alignment: .topTrailing) {
                checkMark.opacity(isChosen && showsCheckMark ? 1 : 0)
            }
    }

    private var checkMark: some View {
        Image(systemName: "checkmark")
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(theme.onAccentPrimary)
            .frame(width: 24, height: 24)
            .background(theme.accentPrimary, in: .circle)
            .overlay { Circle().strokeBorder(theme.canvasBackground, lineWidth: 2) }
            .offset(x: 9, y: -9)
            .accessibilityHidden(true)
    }
}
