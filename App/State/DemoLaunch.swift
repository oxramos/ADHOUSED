#if DEBUG
import ADHOUSEDCore
import Foundation
import SwiftData

/// Launch arguments that put the app in a known state for screenshots and UI tests, for example:
///
///     --demo-household --theme-quattro --open-chore
///
/// `--demo-household` replaces whatever is in the simulator's store. `--chore=shower` picks another chore than the
/// dishwasher for the arguments that open one.
@MainActor
enum DemoLaunch {
    static func apply(_ arguments: [String]) {
        guard arguments.contains(where: { $0.hasPrefix("--") }) else { return }
        let has = { (flag: String) in arguments.contains(flag) }
        let preferences = ADHOUSEDPreferences.shared
        let context = SharedAppGroup.sharedModelContainer.mainContext

        if has("--reset") || has("--demo-household") {
            DemoHousehold.erase(in: context)
            FocusTimerController.shared.cancel()
            OnboardingDraft.forget()
            // Those of the launch before are gone, but nobody swiped them away.
            StartedActivities.forgetAll()
            preferences.hasCompletedOnboarding = false
            preferences.quietModeEnabled = false
            preferences.dailyCapacity = nil
            preferences.vacationBreaks = []
            preferences.activeMemberID = nil
            preferences.freshStartDismissedUntil = nil
            preferences.iconStylePreference = .autoTheme
            preferences.colorSchemePreference = .signature
        }
        if has("--demo-household") {
            DemoHousehold.fill(context, overdue: has("--demo-overdue"), allDone: has("--demo-all-done"))
            // Outside a home's daytime hours nothing is on the Lock Screen, and tests run at any hour.
            if has("--around-the-clock") { DemoHousehold.stayAwake(in: context) }
        }

        for (flag, preset) in themes where has(flag) { preferences.themePreset = preset }
        if has("--dark-mode") { preferences.colorSchemePreference = .dark }
        if has("--light-mode") { preferences.colorSchemePreference = .light }
        if has("--quiet-on") { preferences.quietModeEnabled = true }

        let session = AppSession.shared
        if has("--tab-home") { session.selectedTab = .home }
        if has("--tab-wins") { session.selectedTab = .wins }

        let name = arguments.first { $0.hasPrefix("--chore=") }?.dropFirst("--chore=".count) ?? "dishwasher"
        let chore = DemoHousehold.chore(named: String(name), in: context)
        if has("--open-room") { RouteInbox.shared.open(.room(.kitchen)) }
        if has("--open-add") { RouteInbox.shared.open(.addChore(text: "Vacuum the stairs every week 15 min")) }
        if has("--open-choose") { RouteInbox.shared.open(.helpMeChoose) }
        if has("--open-check-in") { RouteInbox.shared.open(.checkIn) }
        if has("--open-breaks") { RouteInbox.shared.open(.breaks) }
        if has("--open-catalog") { session.sheet = .catalog }
        if has("--open-sharing") { session.sheet = .sharing }
        if has("--open-settings") { RouteInbox.shared.open(.settings(nil)) }
        for page in SettingsPage.allCases where has("--open-settings-\(page.rawValue)") {
            RouteInbox.shared.open(.settings(page))
        }
        if let chore {
            if has("--open-chore") { RouteInbox.shared.open(.chore(chore.id)) }
            if has("--open-editor") { session.sheet = .editChore(chore) }
            if has("--open-not-today") { session.sheet = .notToday(chore) }
            if has("--timer") { FocusTimerController.shared.start(chore, minutes: 5) }
            if has("--open-timer") { RouteInbox.shared.open(.startTimer(choreID: chore.id, minutes: 5)) }
        }
    }

    /// Stands in for Apple Intelligence, which the simulators on a build machine don't have.
    static let hasStepWriter = ProcessInfo.processInfo.arguments.contains("--step-writer")

    static func writeSteps(for request: SmallStepsRequest) async throws -> [String] {
        try await Task.sleep(for: .seconds(1.5))
        return request.stepTooBig == nil
            ? ["Get the sponge from under the sink", "Wet the walls", "Scrub one wall", "Rinse from top to bottom"]
            : ["Do the part at eye level", "Do the rest"]
    }

    /// The page of the gallery to show instead of the app, such as `--gallery-widgets`.
    static let galleryPage: GlanceGallery.Page? = GlanceGallery.Page.allCases.first {
        ProcessInfo.processInfo.arguments.contains("--gallery-\($0.rawValue)")
    }

    private static let themes: [String: ThemePreset] = [
        "--theme-quiet": .quietSanctuary,
        "--theme-japandi": .japandiMoss,
        "--theme-nordic": .nordicDaylight,
        "--theme-matcha": .matchaOat,
        "--theme-lofi": .lofiDusk,
        "--theme-oceanic": .oceanicFocus,
        "--theme-brutalist": .chunkyNeoBrutalistPop,
        "--theme-bento": .warmTactileBento,
        "--theme-quattro": .omarchyQuattro,
        "--theme-catppuccin": .omarchyCatppuccin,
        "--theme-kanagawa": .omarchyKanagawa,
        "--theme-rosepine": .omarchyRosePine,
        "--theme-nord": .omarchyNord,
        "--theme-matteblack": .omarchyMatteBlack,
        "--theme-everforest": .omarchyEverforest,
        "--theme-gruvbox": .omarchyGruvbox,
        "--theme-cyberpunk": .omarchyCyberpunk,
        "--theme-minimal": .quattroMinimal,
        "--theme-ash": .quattroAsh,
        "--theme-amber": .omarchyAmber,
        "--theme-solar": .omarchySolarFlare
    ]
}

/// A believable two-person home with a few weeks of history.
@MainActor
enum DemoHousehold {
    static func erase(in context: ModelContext) {
        try? context.delete(model: CompletionRecord.self)
        try? context.delete(model: DeferralEvent.self)
        try? context.delete(model: ChoreTask.self)
        try? context.delete(model: HouseholdMember.self)
        try? context.delete(model: Household.self)
        try? context.save()
    }

    static func stayAwake(in context: ModelContext) {
        guard let household = try? context.fetch(FetchDescriptor<Household>()).first else { return }
        household.awakeStartMinutes = 0
        household.awakeEndMinutes = TimeOfDay.latest
        try? context.save()
    }

    /// - Parameter name: A part of the chore's title.
    static func chore(named name: String, in context: ModelContext) -> ChoreTask? {
        let match = #Predicate<ChoreTask> { $0.title.localizedStandardContains(name) }
        return try? context.fetch(FetchDescriptor(predicate: match)).first
    }

    private struct Sample {
        var title: String
        var icon: String
        var room: RoomCategory
        var everyDays: Int
        /// Days since it was last done.
        var daysAgo: Double
        var minutes: Int
        var tier: ReminderIntensityTier = .gentlePings
        var assignment: AssignmentMode = .anyone
        var schedule: ScheduleMode = .rollingFromLastDone
        var firstStep = ""
        var steps = ""
        var energy: EnergyLevel = .steady
    }

    private static let samples: [Sample] = [
        Sample(title: "Load the dishwasher", icon: "dishwasher.fill", room: .kitchen, everyDays: 1, daysAgo: 1.1, minutes: 5, tier: .stickyLiveActivity, firstStep: "Open the door and put away the top shelf", steps: "Load plates and bowls\nAdd a tablet\nPress start", energy: .lowSpoons),
        Sample(title: "Wipe the counters", icon: "sparkles", room: .kitchen, everyDays: 2, daysAgo: 2.3, minutes: 4, firstStep: "Grab the cloth by the kettle", energy: .lowSpoons),
        Sample(title: "Take out the trash", icon: "trash.fill", room: .entryAndTrash, everyDays: 3, daysAgo: 4, minutes: 5, tier: .cutoffSystemAlarm, assignment: .alternating, firstStep: "Tie the bag", energy: .lowSpoons),
        Sample(title: "Water the plants", icon: "leaf.fill", room: .petsAndPlants, everyDays: 7, daysAgo: 7.2, minutes: 10, assignment: .assigned, firstStep: "Fill the watering can"),
        Sample(title: "Scoop the litter box", icon: "cat.fill", room: .petsAndPlants, everyDays: 1, daysAgo: 0.6, minutes: 3, tier: .stickyLiveActivity, assignment: .alternating, energy: .lowSpoons),
        Sample(title: "Change the sheets", icon: "bed.double.fill", room: .bedroom, everyDays: 14, daysAgo: 9, minutes: 15, energy: .deepClean),
        Sample(title: "Clear the floordrobe", icon: "hanger", room: .bedroom, everyDays: 4, daysAgo: 1, minutes: 10),
        Sample(title: "Clean the shower", icon: "shower.fill", room: .bathroom, everyDays: 14, daysAgo: 5, minutes: 20, energy: .deepClean),
        Sample(title: "Swap the towels", icon: "drop.fill", room: .bathroom, everyDays: 7, daysAgo: 4, minutes: 5, energy: .lowSpoons),
        Sample(title: "Vacuum the living room", icon: "fanblades.fill", room: .living, everyDays: 7, daysAgo: 3, minutes: 15),
        Sample(title: "Run a load of laundry", icon: "washer.fill", room: .laundry, everyDays: 4, daysAgo: 2, minutes: 10, assignment: .alternating),
        Sample(title: "Sort the mail pile", icon: "envelope.open.fill", room: .general, everyDays: 14, daysAgo: 20, minutes: 10, schedule: .flexibleWhenAble),
        Sample(title: "Dust the keyboard shelf", icon: "keyboard.fill", room: .living, everyDays: 30, daysAgo: 40, minutes: 10, schedule: .flexibleWhenAble)
    ]

    static func fill(_ context: ModelContext, overdue: Bool, allDone: Bool, now: Date = .now) {
        let household = Household(name: "Our place", createdAt: now, updatedAt: now)
        context.insert(household)
        let people = [("Alex", "🦊", "#3E9B6C"), ("Sam", "🦦", "#3B66FF")].enumerated().map { index, person in
            HouseholdMember(
                householdID: household.id,
                displayName: person.0,
                emoji: person.1,
                accentHex: person.2,
                sortOrder: index
            )
        }
        people.forEach(context.insert)

        for (index, sample) in samples.enumerated() {
            let lastDone: Date
            if allDone {
                lastDone = now.addingTimeInterval(-Double(index % 4) * 1_200 - 600)
            } else {
                let days = overdue ? sample.daysAgo + Double(sample.everyDays) * 2.5 : sample.daysAgo
                lastDone = now.addingTimeInterval(-days * 86_400)
            }
            let chore = ChoreTask(
                householdID: household.id,
                title: sample.title,
                iconSymbol: sample.icon,
                room: sample.room,
                scheduleMode: sample.schedule,
                intervalUnit: .days,
                intervalCount: sample.everyDays,
                lastCompletedAt: lastDone,
                lastCompletedByMemberID: people[index % 2].id,
                energyLevel: sample.energy,
                estimatedMinutes: sample.minutes,
                nagIntervalMinutes: 60,
                intensityTier: sample.tier,
                assignmentMode: sample.assignment,
                assignedMemberIDs: sample.assignment == .assigned ? [people[1].id] : people.map(\.id),
                firstStep: sample.firstStep,
                createdAt: now.addingTimeInterval(-40 * 86_400)
            )
            chore.microStepsText = sample.steps
            context.insert(chore)
            addHistory(for: chore, sample: sample, lastDone: lastDone, people: people, offset: index, in: context)
        }

        let preferences = ADHOUSEDPreferences.shared
        preferences.activeMemberID = people[0].id
        preferences.hasCompletedOnboarding = true
        try? context.save()
    }

    /// Five weeks of roughly regular completions, alternating between both people.
    private static func addHistory(
        for chore: ChoreTask,
        sample: Sample,
        lastDone: Date,
        people: [HouseholdMember],
        offset: Int,
        in context: ModelContext
    ) {
        let jitter: [Double] = [0, 0.3, -0.2, 0.4, 0.1, -0.3]
        let count = min(24, max(1, 35 / sample.everyDays))
        for step in 0..<count {
            let days = Double(step * sample.everyDays) + (step == 0 ? 0 : jitter[(step + offset) % jitter.count])
            let record = CompletionRecord(
                taskID: chore.id,
                householdID: chore.householdID,
                completedAt: lastDone.addingTimeInterval(-days * 86_400),
                completedByMemberID: people[(step + offset) % 3 == 0 ? 1 : 0].id,
                sprintSecondsElapsed: step % 3 == 1 ? sample.minutes * 60 + 40 : nil
            )
            context.insert(record)
        }
        chore.totalCompletionsCount = count
    }
}
#endif
