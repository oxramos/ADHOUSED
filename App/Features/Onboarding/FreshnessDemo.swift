import ADHOUSEDCore
import SwiftUI

/// The idea behind the app in one example: a chore fades from fresh to due within seconds, waits there without any
/// fuss, and is fresh again once it's checked off.
struct FreshnessDemo: View {
    private enum Moment {
        case fresh, fading, due

        var stage: FreshnessStage {
            switch self {
            case .fresh: .fresh
            case .fading: .warming
            case .due: .dueToday
            }
        }

        var fill: Double {
            switch self {
            case .fresh: 1
            case .fading: 0.45
            case .due: 0
            }
        }

        /// What it fades to, and after how many seconds. Nothing follows "due", because something that never stops
        /// moving is hard to read next to.
        var next: (moment: Moment, pause: Double)? {
            switch self {
            case .fresh: (.fading, 1.4)
            case .fading: (.due, 2.2)
            case .due: nil
            }
        }
    }

    @State private var moment = Moment.fresh
    @State private var timesDone = 0
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let chore = "Do the dishes"

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if dynamicTypeSize.isAccessibilitySize {
                HStack {
                    dial
                    Spacer()
                    check
                }
                words
            } else {
                HStack(spacing: 14) {
                    dial
                    words
                    check
                }
            }
            Text("Chores fade from fresh to due. Nothing is ever overdue.")
                .themeFont(.body, in: theme)
                .foregroundStyle(theme.primaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
        .adCard()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Example")
        .task(id: timesDone) { await fade() }
    }

    private var dial: some View {
        FreshnessDial(iconSymbol: "fork.knife", fill: moment.fill, stage: moment.stage, size: 58)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(chore)
                .themeFont(.cardTitle, in: theme)
                .foregroundStyle(theme.primaryInk)
            // The longest status holds the space, so the card keeps its height while the words change.
            Text(status(at: .due))
                .hidden()
                .overlay(alignment: .topLeading) {
                    Text(status(at: moment))
                        .foregroundStyle(theme.ink(for: moment.stage))
                        .contentTransition(.opacity)
                }
                .themeFont(.captionStrong, in: theme)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var check: some View {
        CheckCircleButton(
            choreTitle: chore,
            isDone: moment == .fresh && timesDone > 0,
            color: theme.color(for: moment.stage),
            action: finish
        )
    }

    private func status(at moment: Moment) -> String {
        switch moment {
        case .fresh: timesDone == 0 ? "Just done" : "Done, and fresh again"
        case .fading: "A few days later"
        case .due: "Due. Tap the circle once it's done."
        }
    }

    private func finish() {
        guard moment != .fresh else { return }
        HapticsEngine.shared.playCompletionCelebration()
        withAnimation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.7)) { moment = .fresh }
        timesDone += 1
    }

    private func fade() async {
        while let next = moment.next {
            guard (try? await Task.sleep(for: .seconds(next.pause))) != nil else { return }
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 1.4)) { moment = next.moment }
        }
    }
}
