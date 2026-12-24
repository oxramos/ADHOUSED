import ADHOUSEDCore
import SwiftUI

/// Something a step's button does.
struct OnboardingAction {
    let title: String
    var isEnabled = true
    let perform: () -> Void
}

/// One step of onboarding: what it asks, the answers, and the way forward where a thumb can reach it.
struct OnboardingPage<Content: View>: View {
    let step: OnboardingStep
    let title: String
    let message: String
    let main: OnboardingAction
    var other: OnboardingAction?
    /// A short line above the button, such as how many chores are picked.
    var status: String?
    @ViewBuilder let content: Content

    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // At the largest text sizes the bar would cover half the screen, so only the main button stays in it.
        let isLarge = dynamicTypeSize.isAccessibilitySize

        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                ScreenHeader(title, subtitle: message)
                if isLarge { statusLine }
                content
                if isLarge { otherButton }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 26)
        }
        .scrollDismissesKeyboard(.interactively)
        .background { ThemedCanvas() }
        .safeAreaBar(edge: .bottom, spacing: 0) {
            VStack(spacing: 4) {
                if !isLarge { statusLine.padding(.bottom, 4) }
                Button(main.title, action: main.perform)
                    .buttonStyle(.ad(.primary, size: .large, expands: true))
                    .disabled(!main.isEnabled)
                if !isLarge { otherButton }
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 6)
        }
        // The bar has plain text in it, which a soft edge would leave on top of whatever scrolls by.
        .scrollEdgeEffectStyle(.hard, for: .bottom)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) { OnboardingProgress(step: step) }
                .sharedBackgroundVisibility(.hidden)
        }
    }

    @ViewBuilder
    private var statusLine: some View {
        if let status {
            Text(status)
                .themeFont(.captionStrong, in: theme)
                .foregroundStyle(theme.secondaryInk)
                .multilineTextAlignment(dynamicTypeSize.isAccessibilitySize ? .leading : .center)
                .contentTransition(.numericText())
        }
    }

    @ViewBuilder
    private var otherButton: some View {
        if let other {
            Button(other.title, action: other.perform)
                .buttonStyle(.ad(.quiet, expands: true))
                .disabled(!other.isEnabled)
        }
    }
}

/// How far along onboarding is, as quiet dots. The current one is longer, so it doesn't take color to see.
private struct OnboardingProgress: View {
    let step: OnboardingStep
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        if let position = OnboardingStep.questions.firstIndex(of: step) {
            HStack(spacing: 6) {
                ForEach(OnboardingStep.questions.indices, id: \.self) { index in
                    Capsule()
                        .fill(index <= position ? theme.accentPrimary : theme.secondaryInk.opacity(0.3))
                        .frame(width: index == position ? 22 : 7, height: 7)
                }
            }
            .accessibilityElement()
            .accessibilityLabel("Step \(position + 1) of \(OnboardingStep.questions.count)")
        }
    }
}
