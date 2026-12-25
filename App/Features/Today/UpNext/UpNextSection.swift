import ADHOUSEDCore
import SwiftUI

/// The up next card with its heading: what to do now, and a way to choose something else.
struct UpNextSection: View {
    let item: ChoreItem
    let home: HouseholdSnapshot
    /// The chore is from tomorrow and here for a head start.
    let isAhead: Bool
    let timer: FocusTimerSession?
    let isRoomy: Bool
    let onLeaveForTomorrow: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(AppSession.self) private var session

    var body: some View {
        if !isRoomy {
            SectionHeading(heading) {
                if offersChoosing && !dynamicTypeSize.isAccessibilitySize {
                    helpMeChooseButton
                }
            }
            .themedListRow(top: 21, bottom: 3)
        }
        ZStack {
            UpNextCard(item: item, home: home, timer: timer, options: options, isRoomy: isRoomy)
                .id(item.id)
                .transition(MakeWay(isCalm: reduceMotion))
        }
        .animation(.snappy, value: item.id)
        .choreActions(for: item, home: home)
        .themedListRow(top: isRoomy ? 36 : 5)
    }

    private var heading: String {
        if timer != nil { return "Right now" }
        return isAhead ? "From tomorrow" : "Up next"
    }

    private var helpMeChooseButton: some View {
        Button("Help me choose", systemImage: "wand.and.stars") { session.present(.helpMeChoose) }
            .buttonStyle(.ad(.quiet, size: .small))
            // Its target is taller than the heading, which would otherwise push the card down.
            .padding(.vertical, -10)
            .padding(.trailing, -10)
    }

    private var offersChoosing: Bool {
        home.dueForMe.count + home.openForMe.count > 1
    }

    /// What to do instead. Nobody needs that while the timer runs.
    private var options: [UpNextOption] {
        if timer != nil { return [] }
        if isAhead {
            return [UpNextOption(title: "Leave it for tomorrow", action: onLeaveForTomorrow)]
        }
        var options: [UpNextOption] = []
        // Chores that still show their check mark count, so the buttons don't move while the card waits for the next one.
        if home.dueToday.contains(where: { $0.id != item.id && $0.freshness.isActionableToday }) {
            options.append(UpNextOption(title: "Something else") {
                session.suggestSomethingElse(than: item.chore, from: home.remaining)
            })
        }
        options.append(UpNextOption(title: "Not today") { session.present(.notToday(item.chore)) })
        // There is no room for it in the heading.
        if offersChoosing && (isRoomy || dynamicTypeSize.isAccessibilitySize) {
            options.append(UpNextOption(title: "Help me choose") { session.present(.helpMeChoose) })
        }
        return options
    }
}

/// The chore that was on the card makes way to one side while the next one slides in from the other. Calm, they fade.
private struct MakeWay: Transition {
    let isCalm: Bool

    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .scaleEffect(phase == .didDisappear && !isCalm ? 0.94 : 1)
            // Zero in place, and in opposite directions before and after.
            .offset(x: isCalm ? 0 : -110 * phase.value)
            .opacity(phase.isIdentity ? 1 : 0)
    }
}
