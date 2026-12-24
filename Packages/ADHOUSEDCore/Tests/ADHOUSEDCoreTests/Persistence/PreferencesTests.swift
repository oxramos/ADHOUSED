import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("Settings shared by the app and its widgets")
struct PreferencesTests {
    /// The shared settings on one iPhone. Every process there has its own copy of them in memory.
    private final class SharedDefaults: UserDefaults {
        private(set) var changes = 0

        override func set(_ value: Any?, forKey key: String) {
            changes += 1
            super.set(value, forKey: key)
        }

        override func removeObject(forKey key: String) {
            changes += 1
            super.removeObject(forKey: key)
        }
    }

    private func withDefaults(_ check: (SharedDefaults) throws -> Void) throws {
        let name = "adhoused.tests.\(UUID().uuidString)"
        let defaults = try #require(SharedDefaults(suiteName: name))
        defer { UserDefaults.standard.removePersistentDomain(forName: name) }
        try check(defaults)
    }

    /// The value of every setting by its name, so that no test can forget a new one.
    private func values(of settings: ADHOUSEDPreferences) -> [String: String] {
        let stored = Mirror(reflecting: settings).children.compactMap { child -> (String, String)? in
            guard let name = child.label, name.hasPrefix("_"), !name.hasPrefix("_$") else { return nil }
            // The visit before this one only matters until the app is closed.
            return name == "_previousAppOpenedAt" ? nil : (name, String(describing: child.value))
        }
        return Dictionary(stored) { first, _ in first }
    }

    private func changeEverything(in settings: ADHOUSEDPreferences) {
        settings.themePreset = .omarchyNord
        settings.colorSchemePreference = .dark
        settings.iconStylePreference = .boldBadge
        settings.displayLetteringStyle = .omarchyBlock
        settings.setColorOverrides(ThemeColorOverrides(accentPrimaryHex: "#FFAA33"), for: .omarchyNord)
        settings.bionicReadingEnabled = true
        settings.hapticsEnabled = false
        settings.celebrationsEnabled = false
        settings.quietModeEnabled = true
        settings.dailyCapacity = DailyCapacity(energy: .low, minutesAvailable: 15, checkedInAt: TestTime.noon)
        settings.defaultTimerMinutes = 25
        settings.liveActivityMode = .allDueToday
        settings.startsLiveActivityEachMorning = true
        settings.showsBadge = true
        settings.groupsNearbyReminders = false
        settings.hasSeenWidgetGuide = true
        settings.openChoresDigestConfig = OpenChoresDigestConfig(isEnabled: false, weekdays: [1], hour: 8, minute: 15)
        settings.vacationBreaks = [
            VacationBreakWindow(startDate: TestTime.noon, endDate: TestTime.noon.addingTimeInterval(.days(3)))
        ]
        settings.activeMemberID = UUID()
        settings.hasCompletedOnboarding = true
        settings.addOrUpdateCustomCatalogTemplate(template("Water the herbs"))
        settings.cloudShareZoneOwnerName = "_a1b2c3"
        settings.isAcceptedCloudShareParticipant = true
        settings.cloudShareURLString = "https://www.icloud.com/share/abc"
        settings.lastAppOpenedAt = TestTime.noon
        settings.freshStartDismissedUntil = TestTime.noon
        settings.pendingSprintLaunchTaskID = UUID()
    }

    private func template(_ title: String) -> StarterChoreTemplate {
        StarterChoreTemplate(title: title, iconSymbol: "leaf.fill", room: .petsAndPlants)
    }

    // MARK: Several processes

    @Test("Every setting is still there after the app was closed")
    func restart() throws {
        try withDefaults { defaults in
            let usual = values(of: ADHOUSEDPreferences(defaults: defaults))
            let settings = ADHOUSEDPreferences(defaults: defaults)
            changeEverything(in: settings)
            let changed = values(of: settings)
            #expect(changed.filter { usual[$0.key] == $0.value }.isEmpty, "This test should change every setting")
            #expect(values(of: ADHOUSEDPreferences(defaults: defaults)) == changed)
        }
    }

    @Test("Reloading picks up everything another process changed, and writes nothing itself")
    func reload() throws {
        try withDefaults { defaults in
            let app = ADHOUSEDPreferences(defaults: defaults)
            let usual = values(of: app)
            let widget = ADHOUSEDPreferences(defaults: defaults)
            changeEverything(in: widget)
            let changes = defaults.changes
            app.reloadFromSharedDefaults()
            #expect(values(of: app) == values(of: widget))
            #expect(defaults.changes == changes)

            // Settings that are gone go back to what they usually are.
            for key in defaults.dictionaryRepresentation().keys where key.hasPrefix("adhoused.") {
                defaults.removeObject(forKey: key)
            }
            app.reloadFromSharedDefaults()
            #expect(values(of: app) == usual)
            #expect(defaults.dictionaryRepresentation().keys.filter { $0.hasPrefix("adhoused.") }.isEmpty)
        }
    }

    @Test("After reloading, changes are saved again")
    func savingAfterReload() throws {
        try withDefaults { defaults in
            let app = ADHOUSEDPreferences(defaults: defaults)
            app.reloadFromSharedDefaults()
            app.showsBadge = true
            #expect(ADHOUSEDPreferences(defaults: defaults).showsBadge)
        }
    }

    @Test("Something this version can't read counts as not set, and isn't thrown away")
    func unknownValues() throws {
        try withDefaults { defaults in
            defaults.set("aurora", forKey: "adhoused.themePreset")
            defaults.set(900, forKey: "adhoused.defaultTimerMinutes")
            defaults.set(Data("?".utf8), forKey: "adhoused.vacationBreaksJSON")
            let settings = ADHOUSEDPreferences(defaults: defaults)
            settings.reloadFromSharedDefaults()
            #expect(settings.themePreset == .quietSanctuary)
            #expect(settings.defaultTimerMinutes == 5)
            #expect(settings.vacationBreaks.isEmpty)
            #expect(defaults.string(forKey: "adhoused.themePreset") == "aurora")
            #expect(defaults.data(forKey: "adhoused.vacationBreaksJSON") == Data("?".utf8))
        }
    }

    // MARK: What some of them mean

    @Test("Colors stay with the theme they were picked for")
    func colors() throws {
        try withDefaults { defaults in
            let settings = ADHOUSEDPreferences(defaults: defaults)
            let orange = ThemeColorOverrides(accentPrimaryHex: "#FFAA33")
            #expect(orange.hasAnyCustomization)
            settings.setColorOverrides(orange, for: .matchaOat)
            #expect(settings.colorOverrides(for: .matchaOat) == orange)
            #expect(!settings.colorOverrides(for: .lofiDusk).hasAnyCustomization)
            settings.setColorOverrides(ThemeColorOverrides(), for: .matchaOat)
            #expect(settings.themeColorOverrides.isEmpty)
        }
    }

    @Test("Choosing a theme shows it light or dark the way it was made, unless someone decided otherwise")
    func appearance() throws {
        try withDefaults { defaults in
            let settings = ADHOUSEDPreferences(defaults: defaults)
            settings.selectThemePreset(.omarchyCatppuccin)
            #expect(settings.fixedAppearanceIsDark == true)
            settings.selectThemePreset(.quietSanctuary)
            #expect(settings.fixedAppearanceIsDark == false)

            settings.colorSchemePreference = .system
            #expect(settings.fixedAppearanceIsDark == nil)
            settings.selectThemePreset(.omarchyCatppuccin)
            #expect(settings.fixedAppearanceIsDark == true)

            settings.colorSchemePreference = .light
            settings.selectThemePreset(.lofiDusk)
            #expect(settings.fixedAppearanceIsDark == false)
        }
    }

    @Test("How much fits into a day is only known for that day")
    func capacity() throws {
        try withDefaults { defaults in
            let settings = ADHOUSEDPreferences(defaults: defaults)
            settings.dailyCapacity = DailyCapacity(energy: .low, minutesAvailable: 15, checkedInAt: TestTime.noon)
            func capacity(at time: String) -> DailyCapacity? {
                settings.activeDailyCapacity(at: TestTime.date(time), calendar: TestTime.london)
            }
            #expect(capacity(at: "2026-12-24 23:50")?.minutesAvailable == 15)
            #expect(capacity(at: "2026-12-25 00:10") == nil)
        }
    }

    @Test("A check-in that an earlier version stored still counts, and what was done since is never stored")
    func storedCapacity() throws {
        let day = TestTime.date("2026-12-24 00:00")
        let stored = #"{"energy":"low","minutesAvailable":15,"dayStart":\#(day.timeIntervalSinceReferenceDate)}"#
        let capacity = try JSONDecoder().decode(DailyCapacity.self, from: Data(stored.utf8))
        #expect(capacity == DailyCapacity(energy: .low, minutesAvailable: 15, checkedInAt: day))

        let win = CompletionRecord(taskID: UUID(), householdID: UUID(), completedAt: TestTime.noon)
        let later = capacity.counting([win], by: nil, of: [])
        #expect(later.minutesLeft == 10)
        #expect(try JSONDecoder().decode(DailyCapacity.self, from: JSONEncoder().encode(later)) == capacity)
    }

    @Test("The visit before this one is remembered, not counting a quick look a moment ago")
    func visits() throws {
        try withDefaults { defaults in
            let yesterday = TestTime.noon.addingTimeInterval(-.days(1))
            ADHOUSEDPreferences(defaults: defaults).noteAppOpened(at: yesterday)

            let settings = ADHOUSEDPreferences(defaults: defaults)
            settings.noteAppOpened(at: TestTime.noon)
            #expect(settings.previousAppOpenedAt == yesterday)
            settings.noteAppOpened(at: TestTime.noon.addingTimeInterval(.minutes(10)))
            #expect(settings.previousAppOpenedAt == yesterday)
            settings.noteAppOpened(at: TestTime.noon.addingTimeInterval(.hours(6)))
            #expect(settings.previousAppOpenedAt == TestTime.noon.addingTimeInterval(.minutes(10)))
        }
    }

    @Test("The latest of someone's own chores comes first, and changing one keeps its place")
    func ownChores() throws {
        try withDefaults { defaults in
            let settings = ADHOUSEDPreferences(defaults: defaults)
            var herbs = template("Water the herbs")
            settings.addOrUpdateCustomCatalogTemplate(herbs)
            settings.addOrUpdateCustomCatalogTemplate(template("Feed the snails"))
            herbs.title = "Water the balcony herbs"
            settings.addOrUpdateCustomCatalogTemplate(herbs)
            #expect(settings.customCatalogTemplates.map(\.title) == ["Feed the snails", "Water the balcony herbs"])
            #expect(settings.customCatalogTemplates.map(\.isCustom) == [true, true])
            settings.removeCustomCatalogTemplate(id: herbs.id)
            #expect(settings.customCatalogTemplates.map(\.title) == ["Feed the snails"])
        }
    }

    @Test("Of several breaks, the one that ends last counts, and the next one is the one that starts first")
    func breaks() throws {
        try withDefaults { defaults in
            func vacation(_ title: String, from start: Double, to end: Double) -> VacationBreakWindow {
                VacationBreakWindow(
                    title: title,
                    startDate: TestTime.noon.addingTimeInterval(.days(start)),
                    endDate: TestTime.noon.addingTimeInterval(.days(end))
                )
            }
            let settings = ADHOUSEDPreferences(defaults: defaults)
            settings.vacationBreaks = [
                vacation("Summer", from: 200, to: 220),
                vacation("Weekend", from: -1, to: 1),
                vacation("Holidays", from: -2, to: 10),
                vacation("Spring", from: 90, to: 95),
                vacation("Over", from: -9, to: 0)
            ]
            #expect(settings.activeVacationBreak(at: TestTime.noon)?.title == "Holidays")
            #expect(settings.nextUpcomingVacationBreak(at: TestTime.noon)?.title == "Spring")
            #expect(
                settings.activeOrUpcomingVacationBreaks(at: TestTime.noon).map(\.title)
                    == ["Holidays", "Weekend", "Spring", "Summer"]
            )
        }
    }
}
