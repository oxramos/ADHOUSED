import ADHOUSEDCore
import SwiftUI

struct SuggestionActions: View {
    let minutes: Int
    let onStart: () -> Void
    let onPass: () -> Void
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            Button("Start \(FocusTimerFormat.minutes(minutes))", action: onStart)
                .buttonStyle(.ad(.primary, size: .large, expands: true))
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { others }
                VStack(spacing: 8) { others }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
    }

    @ViewBuilder
    private var others: some View {
        Button("Something else", action: onPass)
            .buttonStyle(.ad(.secondary, expands: true))
        Button("Already did it", action: onDone)
            .buttonStyle(.ad(.secondary, expands: true))
    }
}
