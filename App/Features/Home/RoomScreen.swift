import ADHOUSEDCore
import SwiftUI

/// One room: how it's doing, a chore to begin with, and everything else that happens there.
struct RoomScreen: View {
    let room: RoomCategory
    let home: HouseholdSnapshot

    var body: some View {
        let summary = home.room(room)
        List {
            if let summary {
                RoomContents(summary: summary, home: home)
            } else {
                EmptyRoom(room: room)
                    .themedListRow(top: 40)
            }
        }
        .themedList()
        .animation(.snappy, value: summary?.chores.map(\.id))
        .revealsTitle(room.title)
    }
}

private struct RoomContents: View {
    let summary: RoomSummary
    let home: HouseholdSnapshot
    @Environment(AppSession.self) private var session
    @Environment(FocusTimerController.self) private var timer

    var body: some View {
        let agenda = RoomAgenda(summary.chores)
        ScreenHeader(summary.room.title, subtitle: agenda.sentence(now: home.now)) {
            RoomDial(summary: summary, size: 72)
        }
        .themedListRow(top: 8, bottom: 8)

        if isTimerRunningHere {
            Button("Open timer", systemImage: "timer", action: session.openTimer)
                .buttonStyle(.ad(.primary, size: .large, expands: true))
                .themedListRow(top: 10)
        } else if let chore = agenda.firstChore(for: home.activeMember?.id, at: home.now) {
            // The timer offers the next chore of this room when it's done, so this one tap is enough to get going.
            Button("Start with \(chore.title)", systemImage: "play.fill") { session.startTimer(for: chore) }
                .buttonStyle(.ad(.primary, size: .large, expands: true))
                .accessibilityHint("Starts a timer of \(FocusTimerFormat.minutes(chore.suggestedTimerMinutes))")
                .themedListRow(top: 10)
        }

        ChoreListSection(title: "Due now", items: agenda.due, home: home, showsRoom: false)
        ChoreListSection(title: "Whenever you can", items: agenda.whenAble, home: home, showsRoom: false)
        ChoreListSection(title: "Not due yet", items: agenda.notDueYet, home: home, showsRoom: false)

        AddToRoomButton(room: summary.room, kind: .secondary)
            .themedListRow(top: 21, bottom: 24)
    }

    private var isTimerRunningHere: Bool {
        summary.chores.contains { $0.id == timer.session?.taskID }
    }
}

private struct AddToRoomButton: View {
    let room: RoomCategory
    let kind: ActionButtonStyle.Kind
    @Environment(AppSession.self) private var session

    var body: some View {
        Button("Add a chore here", systemImage: "plus") {
            var draft = QuickAddDraft(room: room)
            draft.stated = [.room]
            session.present(.newChore(draft))
        }
        .buttonStyle(.ad(kind, expands: true))
    }
}

/// Shown when the last chore of the room was moved or deleted while its screen was open.
private struct EmptyRoom: View {
    let room: RoomCategory

    var body: some View {
        EmptyStateView(
            systemImage: room.symbolName,
            title: "No chores here",
            message: "Add one, and this room is back on your home screen."
        ) {
            AddToRoomButton(room: room, kind: .primary)
        }
    }
}
