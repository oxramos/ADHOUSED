import ADHOUSEDCore
import SwiftUI

/// The step to do now, large, with the ones after it smaller. Checking one moves on to the next.
struct TimerStepList: View {
    let timer: FocusTimerSession
    let onToggle: (Int) -> Void
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        let current = timer.steps.indices.first { !timer.finishedStepIndexes.contains($0) }
        VStack(alignment: .leading, spacing: 2) {
            if current == nil {
                Text("That was the last step.")
                    .themeFont(.title, in: theme)
                    .foregroundStyle(theme.primaryInk)
                    .padding(.bottom, 6)
            }
            ForEach(order, id: \.self) { index in
                TimerStepRow(
                    title: timer.steps[index],
                    position: "Step \(index + 1) of \(timer.steps.count)",
                    isCurrent: index == current,
                    isFinished: timer.finishedStepIndexes.contains(index)
                ) {
                    onToggle(index)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .adCard()
    }

    /// Finished steps move below the open ones, where they can still be unchecked.
    private var order: [Int] {
        let finished = timer.finishedStepIndexes
        return timer.steps.indices.filter { !finished.contains($0) } + timer.steps.indices.filter(finished.contains)
    }
}

private struct TimerStepRow: View {
    let title: String
    let position: String
    let isCurrent: Bool
    let isFinished: Bool
    let action: () -> Void
    @Environment(\.adhousedTheme) private var theme
    /// Half the height of a capital letter, which centers the circle on the first line at every text size.
    @ScaledMetric(relativeTo: .title2) private var halfTitleCap: CGFloat = 8.5
    @ScaledMetric(relativeTo: .body) private var halfBodyCap: CGFloat = 5.5

    var body: some View {
        let halfCap = isCurrent ? halfTitleCap : halfBodyCap
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                CheckCircle(isDone: isFinished, size: isCurrent ? 32 : 24)
                    .frame(width: 32)
                    .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + halfCap }
                SalientText(
                    title,
                    style: isCurrent ? .title : .body,
                    color: isCurrent ? theme.primaryInk : theme.secondaryInk
                )
                .strikethrough(isFinished, color: theme.secondaryInk)
            }
            .padding(.vertical, isCurrent ? 8 : 4)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        }
        .buttonStyle(.pressableRow)
        .accessibilityLabel(title)
        .accessibilityValue(isFinished ? "\(position), done" : position)
        .accessibilityHint(isFinished ? "Unchecks this step" : "Checks this step")
    }
}
