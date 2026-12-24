import ADHOUSEDCore

extension FocusTimerController {
    /// Starts a timer that ended once more, with the steps that were already checked. Without a length it carries on
    /// with the time it had left.
    func restart(_ ended: FocusTimerSession, for chore: ChoreTask, minutes: Int? = nil) {
        start(chore, minutes: minutes ?? max(1, Int((ended.remaining() / 60).rounded(.up))))
        ended.finishedStepIndexes.forEach { toggleStep(at: $0) }
        if ended.isPaused && minutes == nil { togglePause() }
    }

    /// A longer length keeps the time already spent. A shorter one starts the countdown over, because the running
    /// one can only grow.
    func changeLength(to minutes: Int, for chore: ChoreTask) {
        guard let current = session else { return }
        let planned = Int((current.plannedSeconds / 60).rounded())
        if current.isTimeUp() {
            extend(byMinutes: minutes)
        } else if minutes > planned {
            extend(byMinutes: minutes - planned)
        } else {
            restart(current, for: chore, minutes: minutes)
        }
    }
}
