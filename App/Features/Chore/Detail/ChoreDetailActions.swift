import ADHOUSEDCore
import SwiftData
import SwiftUI

/// What can be done with the chore right now. "Done" comes first, then ways to begin, then the ways around it.
struct ChoreDetailActions: View {
    let item: ChoreItem
    let home: HouseholdSnapshot
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSession.self) private var session
    @Environment(FocusTimerController.self) private var timer

    private var chore: ChoreTask { item.chore }

    var body: some View {
        VStack(spacing: 10) {
            if let returns = chore.pausedUntil, chore.isTaskPaused(at: home.now) {
                NoticeCard(
                    systemImage: "moon.zzz.fill",
                    title: "Set aside for now",
                    message: "It comes back \(ChorePhrase.moment(returns, now: home.now)) and stays quiet until then."
                ) {
                    Button("Bring it back now") { session.resume(chore, in: modelContext) }
                        .buttonStyle(.ad(.secondary, size: .small))
                }
            }
            Button(isDoneToday ? "Done again" : "Done", systemImage: "checkmark") {
                session.complete(chore, in: modelContext)
                dismiss()
            }
            .buttonStyle(.ad(.primary, size: .large, expands: true))
            timerButtons
            // Centered when they fit on one line.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) { quietButtons }
                FlowChipLayout(horizontalSpacing: 4, verticalSpacing: 0) { quietButtons }
            }
        }
    }

    private var isDoneToday: Bool {
        guard let lastDone = chore.lastCompletedAt, !item.isSettling else { return false }
        return Calendar.current.isDate(lastDone, inSameDayAs: home.now)
    }

    // MARK: Starting

    @ViewBuilder
    private var timerButtons: some View {
        if timer.session?.taskID == chore.id {
            Button("Open timer", systemImage: "timer", action: session.openTimer)
                .buttonStyle(.ad(.secondary, expands: true))
        } else {
            RowOrColumn(spacing: 8) {
                Button("Start \(FocusTimerFormat.minutes(chore.suggestedTimerMinutes))", systemImage: "timer") {
                    session.startTimer(for: chore)
                }
                .buttonStyle(.ad(.secondary, expands: true))
                otherLengths
            }
        }
    }

    /// A small button beside the usual length. Large text puts it on a line of its own, with room for words.
    private var otherLengths: some View {
        let hasOwnLine = dynamicTypeSize.isAccessibilitySize
        return Menu {
            ForEach(ChoreMenu.timerLengths, id: \.self) { minutes in
                Button("Start \(FocusTimerFormat.minutes(minutes))") {
                    session.startTimer(for: chore, minutes: minutes)
                }
            }
        } label: {
            if hasOwnLine {
                Text("Another length")
            } else {
                Image(systemName: "chevron.up.chevron.down")
            }
        }
        .menuStyle(.button)
        .buttonStyle(.ad(.secondary, expands: hasOwnLine))
        .accessibilityLabel("Start with another length")
    }

    // MARK: The ways around it

    private var quietButtons: some View {
        Group {
            if isWaiting {
                Button("Not today") { session.present(.notToday(chore)) }
            }
            Button("I did some of it") {
                session.completePartly(chore, in: modelContext)
                dismiss()
            }
            if home.isShared && chore.isFlexibleWhenAble {
                let isMine = chore.isClaimed(by: home.activeMember?.id, at: home.now)
                Button(isMine ? "Open it to anyone" : "I'll take it") {
                    session.toggleClaim(chore, in: modelContext)
                }
            }
        }
        .buttonStyle(.ad(.quiet, size: .small))
    }

    /// There is nothing to put off when it isn't due yet or has been set aside already.
    private var isWaiting: Bool {
        (item.freshness.isActionableToday || item.freshness.isOpenFlexiblePickup) && !chore.isTaskPaused(at: home.now)
    }
}
