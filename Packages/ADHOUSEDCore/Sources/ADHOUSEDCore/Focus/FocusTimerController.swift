import Foundation
import Observation
import SwiftData

/// The one running chore timer. It is saved in the app group after every change, so it survives the app being
/// closed and stays in step with the Live Activity and the notification that announces the end.
@MainActor
@Observable
public final class FocusTimerController {
    public static let shared = FocusTimerController()

    public private(set) var session: FocusTimerSession?

    /// How a timer ended, which decides what its Live Activity shows last.
    enum Ending {
        case choreDone(minutesSpent: Int)
        case cancelled
    }

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var lastPublish: Task<Void, Never>?
    private static let storageKey = "adhoused.focusTimerSession"

    init(defaults: UserDefaults = SharedAppGroup.sharedUserDefaults) {
        self.defaults = defaults
        session = Self.load(from: defaults)
    }

    // MARK: Changes
    // Each returns the task that updates the Lock Screen. App Intents await it, because the system may suspend
    // the app as soon as an intent returns. Views can ignore it.

    @discardableResult
    public func start(_ chore: ChoreTask, minutes: Int? = nil, now: Date = .now) -> Task<Void, Never> {
        session = FocusTimerSession(
            taskID: chore.id,
            taskTitle: chore.title,
            iconSymbol: chore.iconSymbol,
            room: chore.room,
            steps: chore.timerSteps,
            minutes: minutes ?? chore.suggestedTimerMinutes,
            startedAt: now
        )
        return publish()
    }

    @discardableResult
    public func togglePause(now: Date = .now) -> Task<Void, Never> {
        change { $0.isPaused ? $0.resume(at: now) : $0.pause(at: now) }
    }

    @discardableResult
    public func extend(byMinutes minutes: Int, now: Date = .now) -> Task<Void, Never> {
        change { $0.extend(byMinutes: minutes, at: now) }
    }

    @discardableResult
    public func setLength(minutes: Int, now: Date = .now) -> Task<Void, Never> {
        change { $0.setLength(minutes: minutes, at: now) }
    }

    @discardableResult
    public func toggleStep(at index: Int) -> Task<Void, Never> {
        change { $0.toggleStep(at: index) }
    }

    @discardableResult
    public func cancel() -> Task<Void, Never> {
        end(.cancelled)
    }

    /// Brings back a timer that ended a moment ago, as if it had never stopped.
    @discardableResult
    public func restore(_ ended: FocusTimerSession) -> Task<Void, Never> {
        session = ended
        return publish()
    }

    /// Called when a chore is marked done anywhere. Ends its timer and returns the seconds spent,
    /// or `nil` when the running timer belongs to something else.
    public func finish(choreID: UUID, now: Date = .now) -> Int? {
        guard let session, session.taskID == choreID else { return nil }
        let seconds = session.activeSeconds(at: now)
        end(.choreDone(minutesSpent: max(1, Int((Double(seconds) / 60).rounded()))))
        return seconds
    }

    // MARK: Keeping up with other processes and edits

    /// Picks up a timer started or changed by another process.
    public func reload() {
        let stored = Self.load(from: defaults)
        if stored != session { session = stored }
    }

    /// Drops a timer whose chore was deleted or archived, and follows changes to the chore's name, icon and steps.
    public func reconcile(in context: ModelContext) {
        guard let current = session else { return }
        let match: ChoreTask?
        do {
            try SharedStore.shared.refuseStandIn(context)
            match = try TaskActionService.chore(current.taskID, in: context)
        } catch {
            // A database that can't be read says nothing about the chore, so the timer runs on.
            return
        }
        guard let chore = match, !chore.isArchived else {
            cancel()
            return
        }
        var updated = current
        updated.taskTitle = chore.title
        updated.iconSymbol = chore.iconSymbol
        updated.room = chore.room
        if updated.steps != chore.timerSteps { updated.replaceSteps(with: chore.timerSteps) }
        guard updated != current else { return }
        session = updated
        publish()
    }

    // MARK: Saving and publishing

    private func change(_ edit: (inout FocusTimerSession) -> Void) -> Task<Void, Never> {
        guard var current = session else { return Task {} }
        edit(&current)
        session = current
        return publish()
    }

    @discardableResult
    private func end(_ ending: Ending) -> Task<Void, Never> {
        guard session != nil else { return Task {} }
        session = nil
        return publish(ending: ending)
    }

    @discardableResult
    private func publish(ending: Ending? = nil) -> Task<Void, Never> {
        save()
        FollowUp.reloadControls()
        let session = session
        let previous = lastPublish
        let task = Task {
            // Updates go out in the order they were made, so a quick pause and resume can't arrive swapped.
            await previous?.value
            await FocusTimerPresenter.show(session, ending: ending)
        }
        lastPublish = task
        return task
    }

    private func save() {
        if let session, let data = try? JSONEncoder().encode(session) {
            defaults.set(data, forKey: Self.storageKey)
        } else {
            defaults.removeObject(forKey: Self.storageKey)
        }
    }

    private static func load(from defaults: UserDefaults) -> FocusTimerSession? {
        defaults.data(forKey: storageKey).flatMap { try? JSONDecoder().decode(FocusTimerSession.self, from: $0) }
    }
}

public extension ChoreTask {
    /// Steps to tick off during a timer, starting with "how to begin" when there is one.
    var timerSteps: [String] {
        let start = firstStep.trimmingCharacters(in: .whitespacesAndNewlines)
        let rest = microSteps.filter { $0.caseInsensitiveCompare(start) != .orderedSame }
        return start.isEmpty ? rest : [start] + rest
    }

    /// Timer length offered first: the person's default, or the whole chore when it's shorter than that.
    var suggestedTimerMinutes: Int {
        min(max(1, estimatedMinutes), ADHOUSEDPreferences.shared.defaultTimerMinutes)
    }
}
