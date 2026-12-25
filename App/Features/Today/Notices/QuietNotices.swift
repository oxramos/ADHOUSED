import ADHOUSEDCore
import SwiftData
import SwiftUI

/// Why nothing is due: a break is on.
struct BreakNotice: View {
    let window: VacationBreakWindow
    let home: HouseholdSnapshot
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSession.self) private var session

    var body: some View {
        NoticeCard(
            systemImage: window.iconSymbol,
            title: "You're on a break",
            message: "\(BreakPhrase.range(of: window, now: home.now)). Nothing is due and reminders stay quiet."
        ) {
            Button("End break") { session.endBreak(home: home, in: modelContext) }
                .buttonStyle(.ad(.secondary, size: .small))
        }
    }
}

/// Why reminders are quiet: someone paused them.
struct RemindersPausedNotice: View {
    let until: Date
    let now: Date
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSession.self) private var session

    var body: some View {
        NoticeCard(
            systemImage: "bell.slash.fill",
            title: "Reminders are paused",
            message: "They start again \(ChorePhrase.moment(until, now: now))."
        ) {
            Button("Resume reminders") { session.resumeReminders(pausedUntil: until, in: modelContext) }
                .buttonStyle(.ad(.secondary, size: .small))
        }
    }
}
