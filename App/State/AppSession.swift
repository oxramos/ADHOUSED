import ADHOUSEDCore
import SwiftData
import SwiftUI
import UIKit

enum AppTab: Hashable {
    case today, home, wins
    /// Not a screen: choosing it opens quick add.
    case add
}

/// Screens pushed on the Home tab.
enum HomeDestination: Hashable {
    case room(RoomCategory)
    case allChores
}

/// Every sheet the app can show. Only one is open at a time.
enum AppSheet: Identifiable {
    case quickAdd(text: String?)
    case newChore(QuickAddDraft?)
    case editChore(ChoreTask)
    case choreDetail(ChoreTask)
    case notToday(ChoreTask)
    case helpMeChoose
    case checkIn
    case breaks
    case catalog
    case sharing
    case settings(SettingsPage?)

    /// Tells chores apart by object. Their own `id` can't be read anymore once another iPhone deleted the chore, and
    /// SwiftUI still asks for this while the sheet closes.
    var id: AnyHashable {
        switch self {
        case .quickAdd: "quickAdd"
        case .newChore: "newChore"
        case .editChore(let chore): ["edit", ObjectIdentifier(chore)] as [AnyHashable]
        case .choreDetail(let chore): ["detail", ObjectIdentifier(chore)] as [AnyHashable]
        case .notToday(let chore): ["notToday", ObjectIdentifier(chore)] as [AnyHashable]
        case .helpMeChoose: "helpMeChoose"
        case .checkIn: "checkIn"
        case .breaks: "breaks"
        case .catalog: "catalog"
        case .sharing: "sharing"
        case .settings: "settings"
        }
    }
}

/// Something that didn't work, and what to do about it.
struct Failure {
    let title: String
    let message: String

    init(title: String, message: String) {
        self.title = title
        self.message = message
    }

    /// For a change to the home that was taken back because it couldn't be saved.
    init(title: String = "That wasn't saved", saving error: any Error) {
        self.title = title
        message = (error as? any LocalizedError)?.errorDescription
            ?? "Your chores are unchanged. If this keeps happening, make some room on this iPhone and try again."
    }
}

/// A finished action the person can still take back.
struct UndoOffer: Identifiable {
    let id = UUID()
    let message: String
    let systemImage: String
    let undo: @MainActor () -> Void
}

/// What the app is showing, and the actions every screen shares.
@MainActor
@Observable
final class AppSession {
    static let shared = AppSession()

    // MARK: Navigation

    var selectedTab: AppTab = .today
    var homePath: [HomeDestination] = []
    var sheet: AppSheet?
    var isTimerPresented = false
    @ObservationIgnored private var presentAfterDismissal: (() -> Void)?

    // MARK: Today

    var filter = ChoreFilter()
    /// Chores passed over with "Something else" since the app opened.
    var passedOver: Set<UUID> = []
    /// Chores completed a moment ago, with the freshness they had before, so their rows can finish animating.
    private(set) var settling: [UUID: TaskFreshnessSnapshot] = [:]
    /// Goes up by one with every completed chore. Celebrations watch it.
    private(set) var completionCount = 0

    /// Shown in an alert until dismissed.
    var failure: Failure?

    // MARK: Undo

    private(set) var undoOffer: UndoOffer?
    @ObservationIgnored private var undoExpiry: Task<Void, Never>?
    /// Getting to the button takes longer when it's found by ear or by scanning.
    private static var undoSeconds: TimeInterval {
        UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning ? 30 : 7
    }

    private var preferences: ADHOUSEDPreferences { .shared }
    private var timer: FocusTimerController { .shared }

    // MARK: - Presenting

    /// Shows a sheet, closing whatever is open first.
    func present(_ next: AppSheet) {
        presentWhenClear { self.sheet = next }
    }

    func openTimer() {
        guard timer.session != nil, !isTimerPresented else { return }
        presentWhenClear { self.isTimerPresented = true }
    }

    /// SwiftUI drops a presentation requested while another is still closing, so the next one waits for `onDismiss`.
    private func presentWhenClear(_ show: @escaping () -> Void) {
        if sheet == nil && !isTimerPresented {
            show()
        } else {
            presentAfterDismissal = show
            sheet = nil
            isTimerPresented = false
        }
    }

    func presentationDidDismiss() {
        guard sheet == nil, !isTimerPresented, let show = presentAfterDismissal else { return }
        presentAfterDismissal = nil
        show()
    }

    /// Follows a link from a widget, Live Activity, notification or Siri.
    func open(_ route: AppRoute, in context: ModelContext) {
        switch route {
        case .today:
            closeAll()
            selectedTab = .today
        case .home:
            closeAll()
            homePath = []
            selectedTab = .home
        case .room(let room):
            closeAll()
            homePath = [.room(room)]
            selectedTab = .home
        case .wins:
            closeAll()
            selectedTab = .wins
        case .chore(let id):
            guard let chore = chore(id, in: context) else { return }
            present(.choreDetail(chore))
        case .addChore(let text):
            present(.quickAdd(text: text))
        case .timer:
            openTimer()
        case .startTimer(let id, let minutes):
            guard let chore = chore(id, in: context) else { return }
            startTimer(for: chore, minutes: minutes)
        case .helpMeChoose:
            present(.helpMeChoose)
        case .checkIn:
            present(.checkIn)
        case .breaks:
            present(.breaks)
        case .settings(let page):
            present(.settings(page))
        }
    }

    private func closeAll() {
        presentAfterDismissal = nil
        sheet = nil
        isTimerPresented = false
    }

    private func chore(_ id: UUID, in context: ModelContext) -> ChoreTask? {
        let match = try? context.fetch(FetchDescriptor<ChoreTask>(predicate: #Predicate { $0.id == id })).first
        return match.flatMap { $0.isArchived ? nil : $0 }
    }

    // MARK: - Chores

    func complete(_ chore: ChoreTask, in context: ModelContext) {
        // A second tap while the row is still showing its check mark isn't a second completion.
        guard settling[chore.id] == nil else { return }
        let freshnessBefore = FreshnessCalculator.snapshot(for: chore)
        attempt {
            guard let record = try TaskActionService.completeTask(
                taskID: chore.id,
                byMemberID: preferences.activeMemberID,
                enableWidgetUndoWindow: false,
                in: context
            ) else { return }
            HapticsEngine.shared.playCompletionCelebration()
            settle(chore.id, from: freshnessBefore)
            withAnimation(.snappy) { completionCount += 1 }
            let (choreID, completionID) = (chore.id, record.id)
            offerUndo("\(chore.title) done", systemImage: "checkmark.circle.fill") {
                self.settling[choreID] = nil
                self.attempt { _ = try TaskActionService.removeCompletion(completionID, in: context) }
            }
        }
    }

    /// Logs a partial effort without using up the person's turn.
    func completePartly(_ chore: ChoreTask, in context: ModelContext) {
        attempt {
            guard let record = try TaskActionService.completeTaskPartially(
                taskID: chore.id,
                byMemberID: preferences.activeMemberID,
                in: context
            ) else { return }
            HapticsEngine.shared.playCompletionCelebration()
            let completionID = record.id
            offerUndo("Progress on \(chore.title) saved", systemImage: "circle.lefthalf.filled") {
                self.attempt { _ = try TaskActionService.removeCompletion(completionID, in: context) }
            }
        }
    }

    /// Removes a win from the history. When it was the chore's last one, the chore is open again.
    func takeBack(_ record: CompletionRecord, in context: ModelContext) {
        let chore = chore(record.taskID, in: context)
        let isLatest = !record.isPartial && chore?.lastCompletedAt == record.completedAt
        let title = isLatest ? chore?.title : nil
        attempt {
            guard let removed = try TaskActionService.removeCompletion(record.id, in: context) else { return }
            HapticsEngine.shared.playUndoRewind()
            offerUndo(
                title.map { "\($0) is open again" } ?? "Removed from your history",
                systemImage: "arrow.uturn.backward.circle.fill"
            ) {
                self.attempt { try TaskActionService.putBack(removed, in: context) }
            }
        }
    }

    /// Runs a change and tells the person if it couldn't be saved.
    func attempt(_ change: () throws -> Void) {
        do {
            try change()
        } catch {
            failure = Failure(saving: error)
        }
    }

    private func settle(_ choreID: UUID, from freshness: TaskFreshnessSnapshot) {
        settling[choreID] = freshness
        Task {
            try? await Task.sleep(for: .milliseconds(850))
            withAnimation(.snappy) { settling[choreID] = nil }
        }
    }

    func passOver(_ chore: ChoreTask) {
        HapticsEngine.shared.playMechanicalTap()
        withAnimation(.snappy) { _ = passedOver.insert(chore.id) }
    }

    // MARK: - Timer

    func startTimer(for chore: ChoreTask, minutes: Int? = nil) {
        HapticsEngine.shared.playSprintStart()
        timer.start(chore, minutes: minutes)
        if !isTimerPresented { openTimer() }
    }

    // MARK: - Undo

    func offerUndo(_ message: String, systemImage: String, undo: @escaping @MainActor () -> Void) {
        let offer = UndoOffer(message: message, systemImage: systemImage, undo: undo)
        withAnimation(.snappy) { undoOffer = offer }
        undoExpiry?.cancel()
        undoExpiry = Task {
            try? await Task.sleep(for: .seconds(Self.undoSeconds))
            guard !Task.isCancelled else { return }
            withAnimation(.snappy) { undoOffer = nil }
        }
    }

    func takeUndo() {
        guard let offer = undoOffer else { return }
        HapticsEngine.shared.playUndoRewind()
        undoExpiry?.cancel()
        withAnimation(.snappy) {
            offer.undo()
            undoOffer = nil
        }
    }

    func dismissUndo() {
        undoExpiry?.cancel()
        withAnimation(.snappy) { undoOffer = nil }
    }
}
