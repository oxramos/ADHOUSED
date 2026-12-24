import ADHOUSEDCore
import SwiftData
import SwiftUI

/// A chore that can be done whenever there's time. In a shared home it says who has taken it, or lets you take it.
struct WheneverRow: View {
    let item: ChoreItem
    let home: HouseholdSnapshot
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSession.self) private var session

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Button {
                    session.present(.choreDetail(item.chore))
                } label: {
                    HStack(spacing: 14) {
                        FreshnessDial(iconSymbol: item.chore.iconSymbol, snapshot: item.freshness)
                        VStack(alignment: .leading, spacing: 3) {
                            SalientText(item.chore.title)
                                .strikethrough(item.isSettling, color: theme.secondaryInk)
                            MetaLine([ChorePhrase.duration(minutes: item.chore.estimatedMinutes)] + facts)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityLabel(spokenFacts)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.leading, 14)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.pressableRow)
                .accessibilityHint("Shows details")
                .accessibilityInputLabels([item.chore.title])

                CheckCircleButton(
                    choreTitle: item.chore.title,
                    isDone: item.isSettling,
                    color: theme.color(for: item.freshness.stage)
                ) {
                    session.complete(item.chore, in: modelContext)
                }
                .padding(.trailing, 8)
            }
            if isOpenToTake {
                takeButton
            }
        }
        .adCard(padding: 0, compact: true)
        .adhousedAnimation(.snappy, value: isOpenToTake, reduceMotion: reduceMotion)
        .choreActions(for: item, home: home)
    }

    private var takeButton: some View {
        Button("I'll take it", systemImage: "hand.raised") {
            session.toggleClaim(item.chore, in: modelContext)
        }
        .buttonStyle(.ad(.quiet, size: .small))
        .accessibilityLabel("I'll take it, \(item.chore.title)")
        // Its words line up with the ones above: the row's margin, the dial and the gap, less the button's own padding.
        .padding(.leading, 14 + 46 + 14 - 10)
        // It has room around its words already.
        .padding(.top, -10)
        .padding(.bottom, 2)
    }

    /// The heading says when, so what's left is how long, where and whose it is.
    private var facts: [String] {
        [item.chore.room.title, owner.map { isMine ? "Yours" : $0.displayName }].compactMap { $0 }
    }

    private var spokenFacts: String {
        ([ChorePhrase.spokenDuration(minutes: item.chore.estimatedMinutes)] + facts).joined(separator: ", ")
    }

    private var owner: HouseholdMember? {
        guard home.isShared else { return nil }
        return home.member(item.chore.responsibleMemberID(at: home.now))
    }

    private var isMine: Bool { owner?.id == home.activeMember?.id }

    private var isOpenToTake: Bool {
        home.isShared && !item.isSettling && item.chore.responsibleMemberID(at: home.now) == nil
    }
}
