import ADHOUSEDCore
import SwiftUI

/// Speaks up at the moments worth knowing about while the timer runs.
struct TimerAnnouncer: ViewModifier {
    let timer: FocusTimerSession

    func body(content: Content) -> some View {
        // Pausing or adding time changes the timer, which plans the announcements again.
        content.task(id: timer) { await announceMoments() }
    }

    private func announceMoments() async {
        guard !timer.isPaused else { return }
        let ahead = TimerSpeech.moments(plannedSeconds: timer.plannedSeconds)
            .filter { $0.secondsLeft < timer.remaining() }
        for moment in ahead {
            try? await Task.sleep(for: .seconds(timer.remaining() - moment.secondsLeft))
            guard !Task.isCancelled else { return }
            // Back from the background the moment may have passed long ago.
            guard timer.endsAt.timeIntervalSinceNow > moment.secondsLeft - 5 else { continue }
            AccessibilityNotification.Announcement(moment.message, interrupts: true).post()
        }
    }
}
