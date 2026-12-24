import Foundation
import SwiftData
import Testing
@testable import ADHOUSEDCore

@Suite("Setting up a home")
@MainActor
struct SettingUpTests {
    private typealias Selection = (template: StarterChoreTemplate, seed: InitialFreshnessSeed, assignment: AssignmentMode)

    private let phone: TestPhone

    init() throws {
        phone = try TestPhone(ownsHome: true)
    }

    private func selection(
        _ titles: [String],
        seed: InitialFreshnessSeed = .dueNow,
        assignment: AssignmentMode = .anyone
    ) -> [Selection] {
        titles.map { title in
            let template = StarterChoreTemplate(title: title, iconSymbol: "sparkles", room: .kitchen, firstStep: "Start small")
            return (template: template, seed: seed, assignment: assignment)
        }
    }

    @discardableResult
    private func setUp(name: String, people: [String], chores: [Selection] = []) throws -> Household {
        try phone.act { context, now in
            try TaskActionService.bootstrapHousehold(
                householdName: name,
                memberSpecs: people.map { (name: $0, emoji: "🦊", hex: "#4E9F6E") },
                selectedTemplates: chores,
                in: context,
                preferences: phone.preferences,
                now: now
            )
        }
    }

    @Test("A new home has its name, its people and their first chores")
    func newHome() throws {
        let home = try setUp(name: " The nest ", people: ["Alex", "Sam"], chores: selection(["Dishes", "Counters"]))
        #expect(home.name == "The nest")
        #expect(try phone.people.map(\.displayName) == ["Alex", "Sam"])
        #expect(try phone.people.allSatisfy { $0.householdID == home.id })
        #expect(try phone.titles == ["Counters", "Dishes"])
        #expect(try phone.chores.allSatisfy { $0.householdID == home.id && $0.firstStep == "Start small" })
        #expect(phone.preferences.hasCompletedOnboarding)
        #expect(try phone.preferences.activeMemberID == phone.people.first?.id)
    }

    @Test("New chores come up on their day, but nobody has done them yet unless they say so")
    func notDoneYet() throws {
        try setUp(name: "", people: ["Alex"], chores: selection(["Dishes"], seed: .dueSoon) + selection(["Mop"], seed: .fresh))
        let (dishes, mop) = (try phone.find("Dishes"), try phone.find("Mop"))
        #expect(dishes.lastCompletedAt == nil)
        #expect(!FreshnessCalculator.snapshot(for: dishes, now: TestTime.noon).isActionableToday)
        #expect(mop.lastCompletedAt == TestTime.noon)
        #expect(mop.freshnessAnchorDate == nil)
    }

    @Test("The hours for reminders are saved along with the home")
    func daytime() throws {
        try phone.act { context, now in
            try TaskActionService.bootstrapHousehold(
                householdName: "",
                memberSpecs: [],
                selectedTemplates: [],
                daytime: (start: 7 * 60, end: 20 * 60),
                in: context,
                preferences: phone.preferences,
                now: now
            )
        }
        let home = try #require(try phone.home)
        #expect(home.awakeStartMinutes == 7 * 60)
        #expect(home.awakeEndMinutes == 20 * 60)
    }

    @Test("Without a name or people there's still a home for one")
    func nothingFilledIn() throws {
        #expect(try setUp(name: "  ", people: []).name == "Our home")
        #expect(try phone.people.count == 1)
    }

    @Test("Setting up again keeps the people and chores that are there")
    func again() throws {
        let first = try setUp(name: "The nest", people: ["Alex", "Sam"], chores: selection(["Dishes"]))
        let alex = phone.preferences.activeMemberID
        let second = try setUp(name: "The den", people: ["Kim"], chores: selection(["Laundry"]))
        #expect(second.id == first.id)
        #expect(second.name == "The den")
        #expect(try phone.people.map(\.displayName) == ["Alex", "Sam"])
        #expect(try phone.titles == ["Dishes", "Laundry"])
        #expect(phone.preferences.activeMemberID == alex)
    }

    @Test("Taking turns and choosing someone need two people")
    func turnsNeedTwo() throws {
        try setUp(name: "", people: ["Alex"], chores: selection(["Dishes"], assignment: .alternating))
        let dishes = try phone.find("Dishes")
        #expect(dishes.assignmentMode == .anyone)
        #expect(dishes.assignedMemberIDs.isEmpty)
    }

    @Test("When people take turns, not everything starts with the same one")
    func turnsAreSpread() throws {
        try setUp(
            name: "",
            people: ["Alex", "Sam"],
            chores: selection(["1", "2", "3"], assignment: .alternating) + selection(["4", "5"], assignment: .assigned)
        )
        let people = try phone.people.map(\.id)
        #expect(try phone.chores.map(\.responsibleMemberID) == [people[0], people[1], people[0], people[1], people[0]])
    }

    // MARK: The catalog

    @Test("Adding from the catalog doesn't touch the home itself")
    func adopting() throws {
        try setUp(name: "The nest", people: ["Alex"])
        let home = try #require(try phone.home)
        let lastEdit = home.updatedAt
        let added = try phone.act(at: TestTime.noon.addingTimeInterval(60)) { context, now in
            try TaskActionService.adoptCatalogTemplates(selection(["Balcony herbs"]), in: context, now: now)
        }
        #expect(added.map(\.title) == ["Balcony herbs"])
        #expect(added.allSatisfy { $0.householdID == home.id })
        #expect(home.name == "The nest")
        #expect(home.updatedAt == lastEdit)
    }

    @Test("Adding many chores at once makes two of them due today")
    func firstDay() throws {
        try setUp(name: "", people: ["Alex"])
        let templates = StarterCatalog.allTemplates.prefix(20).map { template in
            var template = template
            template.scheduleMode = .rollingFromLastDone
            return (template: template, seed: InitialFreshnessSeed.autoStagger, assignment: AssignmentMode.anyone)
        }
        let added = try phone.act { try TaskActionService.adoptCatalogTemplates(templates, in: $0, now: $1) }
        #expect(added.count == 20)
        let due = added.filter { FreshnessCalculator.snapshot(for: $0, now: TestTime.noon).isActionableToday }
        #expect(due.count == 2)
    }

    // MARK: Starting over

    @Test("Starting over clears the home, but not how the app looks")
    func startingOver() throws {
        try setUp(name: "The nest", people: ["Alex", "Sam"], chores: selection(["Dishes", "Laundry"]))
        try phone.finish("Dishes")
        try phone.act { context, now in
            try TaskActionService.snoozeTask(taskID: phone.find("Laundry").id, preset: .nextWeek, in: context, now: now)
        }
        try phone.delete("Dishes")
        let preferences = phone.preferences
        preferences.themePreset = .omarchyNord
        preferences.vacationBreaks = [VacationBreakWindow(startDate: TestTime.noon, endDate: TestTime.noon)]
        preferences.customCatalogTemplates = selection(["Balcony herbs"]).map(\.template)

        try phone.act { try TaskActionService.startOver(in: $0, preferences: preferences, now: $1) }
        #expect(try phone.home == nil)
        #expect(try phone.people.isEmpty)
        #expect(try phone.chores.isEmpty)
        #expect(try phone.completions.isEmpty)
        #expect(try phone.context.fetch(FetchDescriptor<DeferralEvent>()).isEmpty)
        #expect(phone.removalLog.entries.isEmpty)
        #expect(!preferences.hasCompletedOnboarding)
        #expect(preferences.activeMemberID == nil)
        #expect(preferences.vacationBreaks.isEmpty)
        #expect(preferences.customCatalogTemplates.isEmpty)
        #expect(preferences.themePreset == .omarchyNord)
    }
}
