import Foundation
import Observation

/// Which chores appear as a Live Activity on the Lock Screen and in the Dynamic Island.
public enum LiveActivityMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case off
    /// Only chores whose reminder style is "Sticky" or "Alarm".
    case importantOnly
    case allDueToday

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .off: "Off"
        case .importantOnly: "Sticky chores only"
        case .allDueToday: "Everything due today"
        }
    }
}

/// Settings shared by the app, its widgets and its Live Activities through the app group.
@Observable
public final class ADHOUSEDPreferences: @unchecked Sendable {
    public static let shared = ADHOUSEDPreferences()

    @ObservationIgnored private let defaults: UserDefaults
    /// True while values are being copied in from the shared defaults, so observers don't write them straight back
    /// and overwrite a newer value from another process.
    @ObservationIgnored private var isReloading = false

    private enum Keys {
        static let themePreset = "adhoused.themePreset"
        static let colorScheme = "adhoused.colorScheme"
        static let quietModeEnabled = "adhoused.quietModeEnabled"
        static let iconStylePreference = "adhoused.iconStylePreference"
        static let displayLetteringStyle = "adhoused.displayLetteringStyle"
        static let bionicReading = "adhoused.bionicReading"
        static let hapticsEnabled = "adhoused.hapticsEnabled"
        static let celebrationsEnabled = "adhoused.celebrationsEnabled"
        static let activeMemberID = "adhoused.activeMemberID"
        static let hasCompletedOnboarding = "adhoused.hasCompletedOnboarding"
        static let vacationBreaksJSON = "adhoused.vacationBreaksJSON"
        static let themeColorOverridesJSON = "adhoused.themeColorOverridesJSON"
        static let customCatalogTemplatesJSON = "adhoused.customCatalogTemplatesJSON"
        static let openChoresDigestConfigJSON = "adhoused.openChoresDigestConfigJSON"
        static let cloudShareZoneOwnerName = "adhoused.cloudShareZoneOwnerName"
        static let isAcceptedCloudShareParticipant = "adhoused.isAcceptedCloudShareParticipant"
        static let cloudShareURLString = "adhoused.cloudShareURLString"
        static let dailyCapacityJSON = "adhoused.dailyCapacityJSON"
        static let lastAppOpenedAt = "adhoused.lastAppOpenedAt"
        static let freshStartDismissedUntil = "adhoused.freshStartDismissedUntil"
        static let pendingSprintLaunchTaskID = "adhoused.pendingSprintLaunchTaskID"
        static let liveActivityMode = "adhoused.liveActivityMode"
        static let startsLiveActivityEachMorning = "adhoused.startsLiveActivityEachMorning"
        static let showsBadge = "adhoused.showsBadge"
        static let groupsNearbyReminders = "adhoused.groupsNearbyReminders"
        static let defaultTimerMinutes = "adhoused.defaultTimerMinutes"
        static let hasSeenWidgetGuide = "adhoused.hasSeenWidgetGuide"
    }

    // MARK: Look

    public var themePreset: ThemePreset {
        didSet { save(themePreset.rawValue, Keys.themePreset) }
    }

    public var colorSchemePreference: ColorSchemePreference {
        didSet { save(colorSchemePreference.rawValue, Keys.colorScheme) }
    }

    public var iconStylePreference: IconStylePreference {
        didSet { save(iconStylePreference.rawValue, Keys.iconStylePreference) }
    }

    public var displayLetteringStyle: DisplayLetteringStyle {
        didSet { save(displayLetteringStyle.rawValue, Keys.displayLetteringStyle) }
    }

    public var themeColorOverrides: [String: ThemeColorOverrides] {
        didSet { saveJSON(themeColorOverrides, Keys.themeColorOverridesJSON) }
    }

    public var bionicReadingEnabled: Bool {
        didSet { save(bionicReadingEnabled, Keys.bionicReading) }
    }

    public var hapticsEnabled: Bool {
        didSet { save(hapticsEnabled, Keys.hapticsEnabled) }
    }

    /// Confetti and other motion when a chore is finished.
    public var celebrationsEnabled: Bool {
        didSet { save(celebrationsEnabled, Keys.celebrationsEnabled) }
    }

    // MARK: Today

    /// Shows one chore at a time.
    public var quietModeEnabled: Bool {
        didSet { save(quietModeEnabled, Keys.quietModeEnabled) }
    }

    public var dailyCapacity: DailyCapacity? {
        didSet { saveJSON(dailyCapacity, Keys.dailyCapacityJSON) }
    }

    /// Length of a timer started without choosing one.
    public var defaultTimerMinutes: Int {
        didSet { save(defaultTimerMinutes, Keys.defaultTimerMinutes) }
    }

    // MARK: Reminders, Lock Screen and widgets

    public var liveActivityMode: LiveActivityMode {
        didSet { save(liveActivityMode.rawValue, Keys.liveActivityMode) }
    }

    /// Asks the system to put today's chores on the Lock Screen at the start of the day without opening the app.
    public var startsLiveActivityEachMorning: Bool {
        didSet { save(startsLiveActivityEachMorning, Keys.startsLiveActivityEachMorning) }
    }

    public var showsBadge: Bool {
        didSet { save(showsBadge, Keys.showsBadge) }
    }

    /// Combines reminders for different chores that would arrive within a few minutes of each other.
    public var groupsNearbyReminders: Bool {
        didSet { save(groupsNearbyReminders, Keys.groupsNearbyReminders) }
    }

    public var hasSeenWidgetGuide: Bool {
        didSet { save(hasSeenWidgetGuide, Keys.hasSeenWidgetGuide) }
    }

    public var openChoresDigestConfig: OpenChoresDigestConfig {
        didSet { saveJSON(openChoresDigestConfig, Keys.openChoresDigestConfigJSON) }
    }

    public var vacationBreaks: [VacationBreakWindow] {
        didSet { saveJSON(vacationBreaks, Keys.vacationBreaksJSON) }
    }

    // MARK: Household

    public var activeMemberID: UUID? {
        didSet { save(activeMemberID?.uuidString, Keys.activeMemberID) }
    }

    public var hasCompletedOnboarding: Bool {
        didSet { save(hasCompletedOnboarding, Keys.hasCompletedOnboarding) }
    }

    public var customCatalogTemplates: [StarterChoreTemplate] {
        didSet { saveJSON(customCatalogTemplates, Keys.customCatalogTemplatesJSON) }
    }

    public var cloudShareZoneOwnerName: String? {
        didSet { save(cloudShareZoneOwnerName, Keys.cloudShareZoneOwnerName) }
    }

    public var isAcceptedCloudShareParticipant: Bool {
        didSet { save(isAcceptedCloudShareParticipant, Keys.isAcceptedCloudShareParticipant) }
    }

    public var cloudShareURLString: String? {
        didSet { save(cloudShareURLString, Keys.cloudShareURLString) }
    }

    // MARK: Session bookkeeping

    public var lastAppOpenedAt: Date? {
        didSet { save(lastAppOpenedAt, Keys.lastAppOpenedAt) }
    }

    /// When the app was open before the current session, used to welcome people back after a gap.
    public var previousAppOpenedAt: Date?

    public var freshStartDismissedUntil: Date? {
        didSet { save(freshStartDismissedUntil, Keys.freshStartDismissedUntil) }
    }

    /// Set by a notification action that asks the app to start a timer once it is in front.
    public var pendingSprintLaunchTaskID: UUID? {
        didSet { save(pendingSprintLaunchTaskID?.uuidString, Keys.pendingSprintLaunchTaskID) }
    }

    public init(defaults: UserDefaults = SharedAppGroup.sharedUserDefaults) {
        self.defaults = defaults
        let stored = StoredValues(defaults: defaults)
        themePreset = stored.themePreset
        colorSchemePreference = stored.colorSchemePreference
        iconStylePreference = stored.iconStylePreference
        displayLetteringStyle = stored.displayLetteringStyle
        themeColorOverrides = stored.themeColorOverrides
        bionicReadingEnabled = stored.bionicReadingEnabled
        hapticsEnabled = stored.hapticsEnabled
        celebrationsEnabled = stored.celebrationsEnabled
        quietModeEnabled = stored.quietModeEnabled
        dailyCapacity = stored.dailyCapacity
        defaultTimerMinutes = stored.defaultTimerMinutes
        liveActivityMode = stored.liveActivityMode
        startsLiveActivityEachMorning = stored.startsLiveActivityEachMorning
        showsBadge = stored.showsBadge
        groupsNearbyReminders = stored.groupsNearbyReminders
        hasSeenWidgetGuide = stored.hasSeenWidgetGuide
        openChoresDigestConfig = stored.openChoresDigestConfig
        vacationBreaks = stored.vacationBreaks
        activeMemberID = stored.activeMemberID
        hasCompletedOnboarding = stored.hasCompletedOnboarding
        customCatalogTemplates = stored.customCatalogTemplates
        cloudShareZoneOwnerName = stored.cloudShareZoneOwnerName
        isAcceptedCloudShareParticipant = stored.isAcceptedCloudShareParticipant
        cloudShareURLString = stored.cloudShareURLString
        lastAppOpenedAt = stored.lastAppOpenedAt
        previousAppOpenedAt = stored.lastAppOpenedAt
        freshStartDismissedUntil = stored.freshStartDismissedUntil
        pendingSprintLaunchTaskID = stored.pendingSprintLaunchTaskID
    }

    /// Picks up changes made by a widget, Live Activity or notification action in another process.
    public func reloadFromSharedDefaults() {
        isReloading = true
        defer { isReloading = false }

        let stored = StoredValues(defaults: defaults)
        update(\.themePreset, stored.themePreset)
        update(\.colorSchemePreference, stored.colorSchemePreference)
        update(\.iconStylePreference, stored.iconStylePreference)
        update(\.displayLetteringStyle, stored.displayLetteringStyle)
        update(\.themeColorOverrides, stored.themeColorOverrides)
        update(\.bionicReadingEnabled, stored.bionicReadingEnabled)
        update(\.hapticsEnabled, stored.hapticsEnabled)
        update(\.celebrationsEnabled, stored.celebrationsEnabled)
        update(\.quietModeEnabled, stored.quietModeEnabled)
        update(\.dailyCapacity, stored.dailyCapacity)
        update(\.defaultTimerMinutes, stored.defaultTimerMinutes)
        update(\.liveActivityMode, stored.liveActivityMode)
        update(\.startsLiveActivityEachMorning, stored.startsLiveActivityEachMorning)
        update(\.showsBadge, stored.showsBadge)
        update(\.groupsNearbyReminders, stored.groupsNearbyReminders)
        update(\.hasSeenWidgetGuide, stored.hasSeenWidgetGuide)
        update(\.openChoresDigestConfig, stored.openChoresDigestConfig)
        update(\.vacationBreaks, stored.vacationBreaks)
        update(\.activeMemberID, stored.activeMemberID)
        update(\.hasCompletedOnboarding, stored.hasCompletedOnboarding)
        update(\.customCatalogTemplates, stored.customCatalogTemplates)
        update(\.cloudShareZoneOwnerName, stored.cloudShareZoneOwnerName)
        update(\.isAcceptedCloudShareParticipant, stored.isAcceptedCloudShareParticipant)
        update(\.cloudShareURLString, stored.cloudShareURLString)
        update(\.lastAppOpenedAt, stored.lastAppOpenedAt)
        update(\.freshStartDismissedUntil, stored.freshStartDismissedUntil)
        update(\.pendingSprintLaunchTaskID, stored.pendingSprintLaunchTaskID)
    }

    private func update<Value: Equatable>(
        _ keyPath: ReferenceWritableKeyPath<ADHOUSEDPreferences, Value>,
        _ value: Value
    ) {
        if self[keyPath: keyPath] != value { self[keyPath: keyPath] = value }
    }

    private func save(_ value: Any?, _ key: String) {
        guard !isReloading else { return }
        if let value {
            defaults.set(value, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
    }

    private func saveJSON<Value: Encodable>(_ value: Value?, _ key: String) {
        guard !isReloading else { return }
        guard let value else {
            defaults.removeObject(forKey: key)
            return
        }
        if let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: key)
        }
    }

    /// One consistent read of everything in the shared defaults, with the app's default for anything missing.
    private struct StoredValues {
        let defaults: UserDefaults

        private func choice<Value: RawRepresentable>(_ key: String, _ fallback: Value) -> Value where Value.RawValue == String {
            defaults.string(forKey: key).flatMap(Value.init(rawValue:)) ?? fallback
        }

        private func flag(_ key: String, _ fallback: Bool) -> Bool {
            defaults.object(forKey: key) as? Bool ?? fallback
        }

        private func json<Value: Decodable>(_ key: String) -> Value? {
            defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(Value.self, from: $0) }
        }

        private func identifier(_ key: String) -> UUID? {
            defaults.string(forKey: key).flatMap(UUID.init(uuidString:))
        }

        var themePreset: ThemePreset { choice(Keys.themePreset, .quietSanctuary) }
        var colorSchemePreference: ColorSchemePreference { choice(Keys.colorScheme, .signature) }
        var iconStylePreference: IconStylePreference { choice(Keys.iconStylePreference, .autoTheme) }
        var displayLetteringStyle: DisplayLetteringStyle { choice(Keys.displayLetteringStyle, .autoTheme) }
        var themeColorOverrides: [String: ThemeColorOverrides] { json(Keys.themeColorOverridesJSON) ?? [:] }
        var bionicReadingEnabled: Bool { flag(Keys.bionicReading, false) }
        var hapticsEnabled: Bool { flag(Keys.hapticsEnabled, true) }
        var celebrationsEnabled: Bool { flag(Keys.celebrationsEnabled, true) }
        var quietModeEnabled: Bool { flag(Keys.quietModeEnabled, false) }
        var dailyCapacity: DailyCapacity? { json(Keys.dailyCapacityJSON) }
        var defaultTimerMinutes: Int {
            let minutes = defaults.integer(forKey: Keys.defaultTimerMinutes)
            return (1...180).contains(minutes) ? minutes : 5
        }
        var liveActivityMode: LiveActivityMode { choice(Keys.liveActivityMode, .importantOnly) }
        var startsLiveActivityEachMorning: Bool { flag(Keys.startsLiveActivityEachMorning, false) }
        var showsBadge: Bool { flag(Keys.showsBadge, false) }
        var groupsNearbyReminders: Bool { flag(Keys.groupsNearbyReminders, true) }
        var hasSeenWidgetGuide: Bool { flag(Keys.hasSeenWidgetGuide, false) }
        var openChoresDigestConfig: OpenChoresDigestConfig { json(Keys.openChoresDigestConfigJSON) ?? OpenChoresDigestConfig() }
        var vacationBreaks: [VacationBreakWindow] { json(Keys.vacationBreaksJSON) ?? [] }
        var activeMemberID: UUID? { identifier(Keys.activeMemberID) }
        var hasCompletedOnboarding: Bool { flag(Keys.hasCompletedOnboarding, false) }
        var customCatalogTemplates: [StarterChoreTemplate] { json(Keys.customCatalogTemplatesJSON) ?? [] }
        var cloudShareZoneOwnerName: String? { defaults.string(forKey: Keys.cloudShareZoneOwnerName) }
        var isAcceptedCloudShareParticipant: Bool { flag(Keys.isAcceptedCloudShareParticipant, false) }
        var cloudShareURLString: String? { defaults.string(forKey: Keys.cloudShareURLString) }
        var lastAppOpenedAt: Date? { defaults.object(forKey: Keys.lastAppOpenedAt) as? Date }
        var freshStartDismissedUntil: Date? { defaults.object(forKey: Keys.freshStartDismissedUntil) as? Date }
        var pendingSprintLaunchTaskID: UUID? { identifier(Keys.pendingSprintLaunchTaskID) }
    }

    // MARK: - Theme

    /// Whether the chosen look is always dark or always light. `nil` means it follows the system.
    public var fixedAppearanceIsDark: Bool? {
        switch colorSchemePreference {
        case .signature: themePreset.signatureIsDark
        case .system: nil
        case .light: false
        case .dark: true
        }
    }

    public func colorOverrides(for preset: ThemePreset) -> ThemeColorOverrides {
        themeColorOverrides[preset.rawValue] ?? ThemeColorOverrides()
    }

    public func setColorOverrides(_ overrides: ThemeColorOverrides, for preset: ThemePreset) {
        themeColorOverrides[preset.rawValue] = overrides.hasAnyCustomization ? overrides : nil
    }

    public func resetColorOverrides(for preset: ThemePreset) {
        themeColorOverrides[preset.rawValue] = nil
    }

    public func selectThemePreset(_ preset: ThemePreset) {
        themePreset = preset
        if preset.signatureIsDark != nil && colorSchemePreference == .system {
            colorSchemePreference = .signature
        }
    }

    /// Remembers this visit, and keeps the time of the one before it when at least an hour has passed.
    public func noteAppOpened(at now: Date = .now) {
        if let lastAppOpenedAt, now.timeIntervalSince(lastAppOpenedAt) > 3600 {
            previousAppOpenedAt = lastAppOpenedAt
        } else if previousAppOpenedAt == nil {
            previousAppOpenedAt = lastAppOpenedAt
        }
        lastAppOpenedAt = now
    }

    // MARK: - Catalog

    public func addOrUpdateCustomCatalogTemplate(_ template: StarterChoreTemplate) {
        var custom = template
        custom.isCustom = true
        if let index = customCatalogTemplates.firstIndex(where: { $0.id == custom.id }) {
            customCatalogTemplates[index] = custom
        } else {
            customCatalogTemplates.insert(custom, at: 0)
        }
    }

    public func removeCustomCatalogTemplate(id: String) {
        customCatalogTemplates.removeAll { $0.id == id }
    }

    // MARK: - Breaks and capacity

    public func activeVacationBreak(at date: Date = .now) -> VacationBreakWindow? {
        vacationBreaks.filter { $0.isActive(at: date) }.max { $0.endDate < $1.endDate }
    }

    public func nextUpcomingVacationBreak(at date: Date = .now) -> VacationBreakWindow? {
        vacationBreaks.filter { $0.isUpcoming(at: date) }.min { $0.startDate < $1.startDate }
    }

    public func activeOrUpcomingVacationBreaks(at date: Date = .now) -> [VacationBreakWindow] {
        vacationBreaks.filter { $0.endDate > date }.sorted { $0.startDate < $1.startDate }
    }

    public func activeDailyCapacity(at now: Date = .now, calendar: Calendar = .current) -> DailyCapacity? {
        guard let dailyCapacity, dailyCapacity.isCurrentDay(at: now, calendar: calendar) else { return nil }
        return dailyCapacity
    }
}
