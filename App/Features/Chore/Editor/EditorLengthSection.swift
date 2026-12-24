import ADHOUSEDCore
import SwiftUI

/// How long the chore takes: the usual lengths, or any other.
struct EditorLengthSection: View {
    @Binding var draft: ChoreDraft
    @State private var showsStepper = false
    @Environment(\.adhousedTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeading("How long it takes")
            ChoiceFlow {
                ForEach(ChoreDraft.usualMinutes, id: \.self) { minutes in
                    ChoiceChip(
                        ChorePhrase.duration(minutes: minutes),
                        spokenTitle: ChorePhrase.spokenDuration(minutes: minutes),
                        isChosen: !isOther && draft.minutes == minutes
                    ) {
                        showsStepper = false
                        draft.setMinutes(minutes)
                    }
                }
                ChoiceChip("Other", isChosen: isOther) { showsStepper = true }
            }
            if isOther {
                Stepper {
                    Text(ChorePhrase.duration(minutes: draft.minutes))
                        .themeFont(.bodyStrong, in: theme)
                        .foregroundStyle(theme.primaryInk)
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(draft.minutes)))
                } onIncrement: {
                    step { $0.lengthen() }
                } onDecrement: {
                    step { $0.shorten() }
                }
                .accessibilityLabel(ChorePhrase.spokenDuration(minutes: draft.minutes))
                .adCard(padding: 12, compact: true)
                .transition(.opacity)
            }
        }
    }

    private var isOther: Bool {
        showsStepper || !ChoreDraft.usualMinutes.contains(draft.minutes)
    }

    private func step(_ change: (inout ChoreDraft) -> Void) {
        // Without this the stepper would disappear on the way past one of the usual lengths.
        showsStepper = true
        withAnimation(.snappy) { change(&draft) }
    }
}
