import ADHOUSEDCore
import SwiftUI

/// Shows whichever notice applies. Each of them can be dealt with, or put away, in one tap.
struct TodayNoticeCard: View {
    let notice: TodayNotice
    let home: HouseholdSnapshot
    let permissions: PermissionStatus
    let onCloseReminders: () -> Void
    let onCloseCheckIn: () -> Void

    var body: some View {
        switch notice {
        case .onBreak(let window):
            BreakNotice(window: window, home: home)
        case .remindersPaused(let until):
            RemindersPausedNotice(until: until, now: home.now)
        case .remindersOff(let obstacle):
            RemindersOffNotice(obstacle: obstacle, permissions: permissions, onClose: onCloseReminders)
        case .freshStart(let ready, let isBack):
            FreshStartNotice(ready: ready, isBack: isBack)
        case .checkIn:
            EnergyNotice(onClose: onCloseCheckIn)
        case .rhythm(let suggestion):
            RhythmNotice(suggestion: suggestion, home: home)
        }
    }
}

/// The buttons of a notice next to each other, or below each other when they don't fit.
struct NoticeActions<Buttons: View>: View {
    @ViewBuilder let buttons: Buttons

    var body: some View {
        FlowChipLayout(horizontalSpacing: 8, verticalSpacing: 0) { buttons }
    }
}
