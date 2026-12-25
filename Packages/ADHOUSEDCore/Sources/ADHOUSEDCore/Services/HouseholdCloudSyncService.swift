import Foundation
import Observation
import SwiftData

/// Keeps a home the same on every iPhone that shares it through iCloud.
///
/// Whatever has to do with the shared home goes through one queue, so a sync never gets in the way of another one or
/// of someone joining or leaving. Changes are always saved on this iPhone first, whatever iCloud says.
@MainActor
@Observable
public final class HouseholdCloudSyncService {
    public static let shared = HouseholdCloudSyncService(cloud: CloudKitHomes())
    public nonisolated static let zoneName = "ADHOUSEDHouseholdZone"

    public private(set) var isSyncing = false
    public private(set) var lastSyncedAt: Date? {
        didSet { defaults.set(lastSyncedAt, forKey: Self.lastSyncedKey) }
    }
    /// What went wrong and what to do about it, or `nil` once a sync worked again.
    public internal(set) var lastSyncErrorMessage: String?
    /// Why iCloud can't be used right now, or `nil` when it can.
    public internal(set) var obstacle: SharingObstacle?
    /// Everyone invited through iCloud. Filled by `refreshPeople()`.
    public internal(set) var people: [SharedHomePerson] = []

    /// Where sharing stands, for the sharing screen.
    public var status: SharingStatus {
        if let obstacle { return .unavailable(obstacle) }
        guard let home = preferences.homeLink else { return .notShared }
        return home.isOwn ? .sharing : .joined
    }

    private static let lastSyncedKey = "adhoused.lastSyncedAt"
    private static let retryDelays: ClosedRange<TimeInterval> = 60...15 * 60

    /// `nil` when this version of the app can't use iCloud.
    let cloud: (any HomeCloud)?
    let preferences: ADHOUSEDPreferences
    let ledgerFile: SyncLedgerFile
    let homesToLeave: HomesToLeave
    let queue = WorkQueue()
    let openDatabase: @MainActor (ModelContext) throws -> ModelContext
    private let defaults: UserDefaults
    private let now: @MainActor () -> Date
    private let wait: @MainActor (TimeInterval) async throws -> Void

    @ObservationIgnored var hasLookedForHome = false
    @ObservationIgnored private var subscribedTo: HomeLink?
    /// A sync that hasn't had its turn yet, so it still covers every change made until then.
    @ObservationIgnored private var waitingSync: Task<Void, any Error>?
    @ObservationIgnored private var waitingPush: Task<Void, Never>?
    @ObservationIgnored private var retry: Task<Void, Never>?
    @ObservationIgnored private var retryDelay = retryDelays.lowerBound

    init(
        cloud: (any HomeCloud)?,
        preferences: ADHOUSEDPreferences = .shared,
        defaults: UserDefaults = SharedAppGroup.sharedUserDefaults,
        ledgerFile: SyncLedgerFile = SyncLedgerFile(),
        openDatabase: @escaping @MainActor (ModelContext) throws -> ModelContext = { try SharedStore.shared.verified($0) },
        now: @escaping @MainActor () -> Date = { .now },
        wait: @escaping @MainActor (TimeInterval) async throws -> Void = { try await Task.sleep(for: .seconds($0)) }
    ) {
        self.cloud = cloud
        self.preferences = preferences
        self.defaults = defaults
        self.ledgerFile = ledgerFile
        self.openDatabase = openDatabase
        self.now = now
        self.wait = wait
        homesToLeave = HomesToLeave(defaults: defaults)
        lastSyncedAt = defaults.object(forKey: Self.lastSyncedKey) as? Date
        obstacle = cloud == nil ? .notInThisBuild : nil
    }

    // MARK: - Syncing

    /// Brings this iPhone and iCloud together. On a new iPhone, this also finds the home the person shares or joined
    /// earlier.
    ///
    /// It costs little to ask often, because a sync that is still waiting for its turn serves everyone. Does nothing in
    /// versions of the app that can't use iCloud.
    public func syncWithCloud(in context: ModelContext) async throws {
        guard cloud != nil else { return }
        let sync = waitingSync ?? queue.add { [self] in
            waitingSync = nil
            try await syncNow(in: context)
        }
        waitingSync = sync
        try await sync.value
    }

    /// Sends a change on its way without making anyone wait. Does nothing while the home isn't shared.
    public func pushChangesIfConnected(in context: ModelContext) {
        guard cloud != nil, preferences.homeLink != nil, waitingPush == nil else { return }
        // A tap in a widget wakes the app only for a moment.
        let time = BackgroundTime(for: "Sending a change to iCloud")
        waitingPush = Task {
            // Changes often come in bursts, like checking off a few chores in a row.
            try? await wait(1)
            waitingPush = nil
            // What goes wrong is kept for the sharing screen and tried again later.
            try? await syncWithCloud(in: context)
            time.end()
        }
    }

    /// Stops everything that's going on in the queue. Callers have something to do that replaces it.
    func cancelSyncs() {
        queue.cancelAll()
        waitingSync = nil
    }

    private func syncNow(in context: ModelContext) async throws {
        let context = try openDatabase(context)
        await leaveUnwantedHomes()
        if preferences.homeLink == nil { try await lookForHome() }
        guard let home = preferences.homeLink else { return }
        do {
            try await exchange(with: home, in: context)
        } catch {
            throw note(error, in: context)
        }
    }

    /// Compares the home here with the one in iCloud and brings both up to date. Only for work in the queue.
    func exchange(with home: HomeLink, in context: ModelContext) async throws {
        guard let cloud else { return }
        isSyncing = true
        defer { isSyncing = false }
        let ledger = ledgerFile.load(zoneID: home.zoneID, homeID: try TaskActionService.home(in: context)?.id)
        let engine = SyncEngine(
            zone: cloud.zone(of: home),
            ownsHome: home.isOwn,
            context: context,
            preferences: preferences,
            ledgerFile: ledgerFile,
            now: now,
            wait: wait,
            tookInChanges: { [self] in catchUp(in: context) }
        )
        do {
            try await engine.run(from: ledger ?? SyncLedger(zoneID: home.zoneID))
        } catch let error where !(error is CloudSyncError || error is CancellationError) {
            throw CloudSyncError.notSaved
        }
        try Task.checkCancellation()
        lastSyncedAt = now()
        lastSyncErrorMessage = nil
        obstacle = nil
        stopRetrying()

        guard subscribedTo?.zoneID != home.zoneID else { return }
        // Without it, changes from the others only show up when the app opens. That's no reason for an alert, and the
        // next sync tries again.
        if (try? await cloud.subscribe(to: home)) != nil { subscribedTo = home }
    }

    /// The others changed something, so everything on this iPhone that depends on it has to follow.
    private func catchUp(in context: ModelContext) {
        if let people = try? TaskActionService.people(in: context),
           !people.contains(where: { $0.id == preferences.activeMemberID }) {
            // Whoever shared the home is usually first on the list, so someone who joined it is more likely the second.
            let isGuest = preferences.homeLink?.isOwn == false && people.count > 1
            preferences.activeMemberID = people.dropFirst(isGuest ? 1 : 0).first?.id
        }
        FollowUp.start(in: context, now: now(), sharesChange: false)
    }

    // MARK: - When something goes wrong

    /// Keeps what went wrong for the sharing screen and does what can be done about it. Returns the error to throw.
    func note(_ error: any Error, in context: ModelContext) -> any Error {
        if error is CancellationError || Task.isCancelled { return CancellationError() }
        guard let error = error as? CloudSyncError else { return error }
        lastSyncErrorMessage = error.localizedDescription
        switch error {
        case .unavailable(let reason): obstacle = reason
        case .homeGone: unlink()
        case _ where error.isTemporary: tryAgainLater(after: error, in: context)
        default: break
        }
        return error
    }

    private func tryAgainLater(after error: CloudSyncError, in context: ModelContext) {
        var delay = retryDelay
        if case .busy(let requested?) = error { delay = max(delay, requested) }
        retryDelay = min(retryDelay * 2, Self.retryDelays.upperBound)
        retry?.cancel()
        retry = Task {
            do { try await wait(delay) } catch { return }
            try? await syncWithCloud(in: context)
        }
    }

    private func stopRetrying() {
        retry?.cancel()
        retry = nil
        retryDelay = Self.retryDelays.lowerBound
    }

    // MARK: - The home this iPhone shares

    /// This iPhone shares `home` from now on. The next sync combines what's here with what's there.
    func link(to home: HomeLink) throws {
        do {
            try ledgerFile.save(SyncLedger(zoneID: home.zoneID, isJoining: true))
        } catch {
            throw CloudSyncError.notSaved
        }
        forgetWhatWasKnown()
        preferences.homeLink = home
    }

    /// Ends this iPhone's part in a shared home. Everything stays as it is here.
    func unlink() {
        preferences.homeLink = nil
        ledgerFile.delete()
        forgetWhatWasKnown()
    }

    private func forgetWhatWasKnown() {
        lastSyncedAt = nil
        people = []
        subscribedTo = nil
        stopRetrying()
    }
}
