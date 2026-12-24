import ADHOUSEDCore
import SwiftData
import SwiftUI

/// A chore in a list. Tap it for details, tap its circle when it's done, or swipe for the common actions.
struct ChoreRow: View {
    let item: ChoreItem
    let home: HouseholdSnapshot
    var showsRoom = true
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSession.self) private var session

    var body: some View {
        HStack(spacing: 0) {
            Button {
                session.present(.choreDetail(item.chore))
            } label: {
                HStack(spacing: 14) {
                    FreshnessDial(iconSymbol: item.chore.iconSymbol, snapshot: item.freshness)
                    VStack(alignment: .leading, spacing: 3) {
                        SalientText(item.chore.title)
                            .strikethrough(item.isSettling, color: theme.secondaryInk)
                        ChoreFacts(item: item, home: home, showsRoom: showsRoom)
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
        .adCard(padding: 0, compact: true)
        .choreActions(for: item, home: home)
    }
}

extension View {
    /// Adds a chore's swipe actions and long-press menu to a list row.
    func choreActions(for item: ChoreItem, home: HouseholdSnapshot) -> some View {
        modifier(ChoreActions(item: item, home: home))
    }
}

private struct ChoreActions: ViewModifier {
    let item: ChoreItem
    let home: HouseholdSnapshot
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSession.self) private var session

    func body(content: Content) -> some View {
        content
            .swipeActions(edge: .leading) {
                Button("Done", systemImage: "checkmark") {
                    session.complete(item.chore, in: modelContext)
                }
                .tint(theme.freshColor)
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                Button("Not today", systemImage: "moon.zzz") {
                    session.present(.notToday(item.chore))
                }
                .tint(theme.accentSecondary)
                Button("Timer", systemImage: "timer") {
                    session.startTimer(for: item.chore)
                }
                .tint(theme.accentPrimary)
            }
            .contextMenu { ChoreMenu(item: item, home: home) }
    }
}

/// Everything that can be done with a chore, for long-press and "more" menus.
struct ChoreMenu: View {
    let item: ChoreItem
    let home: HouseholdSnapshot
    /// The detail sheet already shows these as buttons.
    var includesPrimaryActions = true
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSession.self) private var session

    static let timerLengths = [2, 5, 10, 15, 25]

    var body: some View {
        let chore = item.chore
        if includesPrimaryActions {
            Button("Mark done", systemImage: "checkmark.circle") {
                session.complete(chore, in: modelContext)
            }
            Menu("Start a timer", systemImage: "timer") {
                ForEach(Self.timerLengths, id: \.self) { minutes in
                    Button(FocusTimerFormat.minutes(minutes)) {
                        session.startTimer(for: chore, minutes: minutes)
                    }
                }
            }
        }
        Button("I did some of it", systemImage: "circle.lefthalf.filled") {
            session.completePartly(chore, in: modelContext)
        }
        if home.isShared && chore.isFlexibleWhenAble {
            let isMine = chore.isClaimed(by: home.activeMember?.id, at: home.now)
            Button(isMine ? "Open it to anyone" : "I'll take it", systemImage: "hand.raised") {
                session.toggleClaim(chore, in: modelContext)
            }
        }
        Divider()
        if chore.isTaskPaused(at: home.now) {
            Button("Bring it back now", systemImage: "play.circle") {
                session.resume(chore, in: modelContext)
            }
        } else {
            Button("Not today", systemImage: "moon.zzz") {
                session.present(.notToday(chore))
            }
        }
        Button("Edit", systemImage: "pencil") {
            session.present(.editChore(chore))
        }
    }
}

/// Something finished today, with a way to take it back.
struct DoneRow: View {
    let item: DoneItem
    let home: HouseholdSnapshot
    @Environment(\.adhousedTheme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSession.self) private var session

    private var title: String { item.chore?.title ?? "A deleted chore" }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: item.record.isPartial ? "circle.lefthalf.filled" : "checkmark.circle.fill")
                .font(.system(size: 22))
                .foregroundStyle(theme.freshInk)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .themeFont(.body, in: theme)
                    .foregroundStyle(theme.primaryInk)
                MetaLine([
                    item.record.isPartial ? "Did some" : nil,
                    item.record.completedAt.formatted(date: .omitted, time: .shortened),
                    home.isShared ? item.member?.displayName : nil
                ])
            }
            Spacer(minLength: 0)
            Button("Undo") {
                withAnimation(.snappy) { session.takeBack(item.record, in: modelContext) }
            }
            .buttonStyle(.ad(.quiet, size: .small))
            .accessibilityLabel("Undo \(title)")
        }
        .padding(.leading, 6)
    }
}
