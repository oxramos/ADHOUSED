import ADHOUSEDCore
import SwiftUI

/// The moment after a chore: what just happened, how the day is going, and one more for those who feel like it.
struct TimerFinishedView: View {
    let finished: FinishedTimer
    let home: HouseholdSnapshot
    let onClose: () -> Void
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverOn
    @Environment(\.accessibilitySwitchControlEnabled) private var isSwitchControlOn
    @Environment(AppSession.self) private var session
    @AccessibilityFocusState private var isSummaryFocused: Bool
    /// Every scroll starts the wait before closing over, because someone is still reading.
    @State private var scrollCount = 0

    /// Long enough to read everything and think about it.
    private static let secondsUntilClosing = 60

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                FinishedMark(isPartial: finished.isPartial)
                summary
                if let next = nextChore {
                    OneMoreCard(item: next, home: home)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 18)
            .padding(.vertical, 20)
        }
        .scrollBounceBehavior(.basedOnSize)
        .defaultScrollAnchor(.center, for: .alignment)
        // Above the buttons, so they don't move when the offer goes away.
        .undoToast()
        .safeAreaBar(edge: .bottom) { actions }
        .task { await focusSummary() }
        .onScrollPhaseChange { _, _ in scrollCount += 1 }
        .task(id: scrollCount) { await closeWhenLeftAlone() }
    }

    private var nextChore: ChoreItem? {
        finished.nextChoreID
            .flatMap(home.item(for:))
            .flatMap { $0.freshness.isActionableToday && !$0.isSettling ? $0 : nil }
    }

    private var summary: some View {
        VStack(spacing: 6) {
            Text(finished.timer.taskTitle)
                .themeFont(.cardTitle, in: theme)
                .foregroundStyle(theme.secondaryInk)
            HeroTitle(headline)
            if !details.isEmpty {
                Text(details)
                    .themeFont(.body, in: theme)
                    .foregroundStyle(theme.secondaryInk)
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityFocused($isSummaryFocused)
    }

    private var headline: String {
        if finished.isPartial { return "That counts" }
        return finished.winsToday == 1 ? "That's your first today" : "That's \(finished.winsToday) today"
    }

    private var details: String {
        [timeSpent, whatsLeft].compactMap { $0 }.joined(separator: " ")
    }

    /// Seeing how short a chore really was makes it easier to start next time.
    private var timeSpent: String? {
        guard finished.secondsSpent >= 60 else { return nil }
        let minutes = FocusTimerFormat.minutes(Int((Double(finished.secondsSpent) / 60).rounded()))
        return finished.isPartial ? "You gave it \(minutes)." : "It took \(minutes)."
    }

    private var whatsLeft: String? {
        guard finished.nextChoreID == nil else { return nil }
        return finished.leavesSomeForLater ? "That's today's plan done." : "Nothing else is due today."
    }

    private var actions: some View {
        VStack(spacing: 6) {
            if let next = nextChore {
                let minutes = next.chore.easyStartMinutes
                Button("Start \(FocusTimerFormat.minutes(minutes))") {
                    session.startTimer(for: next.chore, minutes: minutes)
                }
                .buttonStyle(.ad(.primary, size: .large, expands: true))
                Button("That's it for now", action: onClose)
                    .buttonStyle(.ad(.quiet, expands: true))
            } else {
                Button("That's it for now", action: onClose)
                    .buttonStyle(.ad(.primary, size: .large, expands: true))
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
    }

    /// VoiceOver finds the summary only once the new screen has settled.
    private func focusSummary() async {
        try? await Task.sleep(for: .milliseconds(600))
        isSummaryFocused = true
    }

    private func closeWhenLeftAlone() async {
        try? await Task.sleep(for: .seconds(Self.secondsUntilClosing))
        guard !Task.isCancelled, !isVoiceOverOn, !isSwitchControlOn else { return }
        onClose()
    }
}

/// The big check mark, dropping into place.
private struct FinishedMark: View {
    let isPartial: Bool
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasLanded = false

    var body: some View {
        mark
            .scaleEffect(hasLanded || reduceMotion ? 1 : 0.5)
            .onAppear {
                withAnimation(.spring(response: 0.42, dampingFraction: 0.52)) { hasLanded = true }
            }
    }

    @ViewBuilder
    private var mark: some View {
        if isPartial {
            Image(systemName: "circle.lefthalf.filled")
                .font(.system(size: 96, weight: .medium))
                .foregroundStyle(theme.freshInk)
                .accessibilityHidden(true)
        } else {
            CheckCircle(isDone: true, size: 104)
        }
    }
}

private struct OneMoreCard: View {
    let item: ChoreItem
    let home: HouseholdSnapshot
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("One more?")
                .themeFont(.sectionTitle, in: theme)
                .foregroundStyle(theme.primaryInk)
                .accessibilityAddTraits(.isHeader)
            RowOrColumn {
                FreshnessDial(iconSymbol: item.chore.iconSymbol, snapshot: item.freshness, size: 52)
                VStack(alignment: .leading, spacing: 3) {
                    SalientText(item.chore.title)
                    ChoreFacts(item: item, home: home)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
        .adCard()
    }
}
