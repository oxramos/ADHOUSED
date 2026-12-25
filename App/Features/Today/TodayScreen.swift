import ADHOUSEDCore
import SwiftUI

/// What to do now, and how much is left.
struct TodayScreen: View {
    let home: HouseholdSnapshot
    @State private var expanded: Set<TodaySection> = []
    /// The chore on the card, which stays there until it has shown its check mark.
    @State private var shownID: UUID?
    /// A chore from tomorrow that someone wants to get out of the way.
    @State private var aheadID: UUID?
    @State private var permissions = PermissionStatus()
    @AppStorage("todayRemindersNoticeClosedUntil") private var remindersClosedUntil = 0.0
    @AppStorage("todayCheckInNoticeClosedUntil") private var checkInClosedUntil = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(ADHOUSEDPreferences.self) private var preferences
    @Environment(AppSession.self) private var session
    @Environment(FocusTimerController.self) private var timer

    var body: some View {
        NavigationStack {
            Group {
                if home.chores.isEmpty {
                    NoChoresYetView()
                        .toolbar {
                            TodayToolbar(home: home, hasChores: false) { session.present(.settings(nil)) }
                        }
                } else {
                    today
                }
            }
            // iOS doesn't say when permissions change, so they're read again after every trip to iOS Settings.
            .onChange(of: scenePhase, initial: true) { _, phase in
                if phase == .active { Task { await permissions.refresh() } }
            }
        }
    }

    private var today: some View {
        let plan = TodayPlan(
            home: home,
            filter: session.filter,
            shownID: shownID,
            timedID: timer.session?.taskID,
            aheadID: isOnBreak ? nil : aheadID
        )
        let summary = TodaySummary(home: home, plan: plan)
        let notice = self.notice
        return List {
            TodayHeader(summary: summary, date: home.now)
                .themedListRow(top: 8)
            TodayChips(capacity: home.capacity)
            if let notice {
                noticeRow(notice)
            }
            focus(plan, summary: summary)
            if !isOneAtATime {
                TodaySections(plan: plan, home: home, showsRoom: session.filter.room == nil, expanded: $expanded)
            }
        }
        .themedList()
        .contentMargins(.bottom, 24, for: .scrollContent)
        .adhousedAnimation(.snappy, value: plan.arrangement, reduceMotion: reduceMotion)
        .adhousedAnimation(.snappy, value: notice, reduceMotion: reduceMotion)
        .syncsOnPull()
        .revealsTitle(summary.title)
        .toolbar {
            TodayToolbar(home: home) { session.present(.settings(nil)) }
        }
        .onChange(of: plan.upNext?.id, initial: true) { previous, id in
            shownID = id
            if previous != id { announce(plan, summary: summary) }
        }
        .onChange(of: Calendar.current.startOfDay(for: home.now)) { aheadID = nil }
    }

    // MARK: - Rows

    private func noticeRow(_ notice: TodayNotice) -> some View {
        TodayNoticeCard(
            notice: notice,
            home: home,
            permissions: permissions,
            onCloseReminders: { change { remindersClosedUntil = quietUntil(day: 14) } },
            onCloseCheckIn: { change { checkInClosedUntil = quietUntil(day: 1) } }
        )
        .themedListRow(top: 11)
    }

    /// The one thing to look at: the chore to do now, or that there's nothing left to do.
    @ViewBuilder
    private func focus(_ plan: TodayPlan, summary: TodaySummary) -> some View {
        if let item = plan.upNext {
            UpNextSection(
                item: item,
                home: home,
                isAhead: plan.isAhead,
                timer: timer.session.flatMap { $0.taskID == item.id ? $0 : nil },
                isRoomy: isOneAtATime,
                onLeaveForTomorrow: { aheadID = nil }
            )
        } else if session.filter.isActive {
            NothingMatchesView { change { session.filter = ChoreFilter() } }
                .themedListRow(top: 21)
        } else if !isOnBreak {
            DayFinishCard(
                hasDoneSomething: summary.done > 0,
                tomorrow: TomorrowPreview(home: home),
                date: home.now
            ) { chore in
                change { aheadID = chore.id }
            }
            .themedListRow(top: isOneAtATime ? 36 : 21)
        }
        if isOneAtATime {
            Button("Show everything") { change { preferences.quietModeEnabled = false } }
                .buttonStyle(.ad(.quiet, size: .small))
                .frame(maxWidth: .infinity)
                .themedListRow(top: 10)
        }
    }

    // MARK: - State

    private var isOneAtATime: Bool { preferences.quietModeEnabled }
    private var isOnBreak: Bool { preferences.activeVacationBreak(at: home.now) != nil }

    private var notice: TodayNotice? {
        TodayNotice.first(
            for: home,
            preferences: preferences,
            filter: session.filter,
            notifications: permissions.notifications,
            closed: TodayNotice.Closed(
                remindersUntil: Date(timeIntervalSinceReferenceDate: remindersClosedUntil),
                checkInUntil: Date(timeIntervalSinceReferenceDate: checkInClosedUntil)
            )
        )
    }

    private func change(_ edit: () -> Void) {
        HapticsEngine.shared.playMechanicalTap()
        withAnimation(reduceMotion ? nil : .snappy) { edit() }
    }

    /// The start of a day, counted from today, in the form that `@AppStorage` can keep.
    private func quietUntil(day: Int) -> TimeInterval {
        let today = Calendar.current.startOfDay(for: home.now)
        let end = Calendar.current.date(byAdding: .day, value: day, to: today) ?? today
        return end.timeIntervalSinceReferenceDate
    }

    /// VoiceOver says what comes now, because the card changes without anyone touching it.
    private func announce(_ plan: TodayPlan, summary: TodaySummary) {
        let message = plan.upNext.map { "Up next: \($0.chore.title)" } ?? (summary.done > 0 ? "All done for today" : nil)
        guard let message else { return }
        AccessibilityNotification.Announcement(message, interrupts: false).post()
    }
}
