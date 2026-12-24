import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("The chore catalog")
struct CatalogTests {
    private let templates = StarterCatalog.allTemplates

    @Test("Every built-in chore says how to begin and has a sensible size", arguments: StarterCatalog.allTemplates)
    func complete(template: StarterChoreTemplate) {
        #expect(!template.title.isEmpty)
        #expect(!template.firstStep.isEmpty)
        #expect(!template.isCustom)
        #expect((1...120).contains(template.estimatedMinutes))
        #expect(template.intervalCount >= 1)
        #expect(template.fixedWeekdays.allSatisfy { (1...7).contains($0) })
        #expect(template.scheduleMode != .fixedCalendar || !template.fixedWeekdays.isEmpty)
    }

    @Test("No chore is in it twice, and every room has some")
    func unique() {
        #expect(Set(templates.map(\.id)).count == templates.count)
        #expect(Set(templates.map(\.title)).count == templates.count)
        #expect(Set(templates.map(\.room)) == Set(RoomCategory.allCases))
    }

    @Test("A search finds chores by any words, in any order, by their room or another name", arguments: [
        ("dishes", "Do the dishes"),
        ("sheets bed", "Change the bed sheets"),
        ("DISHWASHER", "Do the dishes"),
        ("hoover", "Vacuum the floors")
    ])
    func searching(query: String, title: String) {
        #expect(StarterCatalog.search(query, in: templates).first?.title == title)
    }

    @Test("A search for something else finds nothing, and one for nothing finds everything")
    func otherSearches() {
        #expect(StarterCatalog.search("submarine", in: templates).isEmpty)
        #expect(StarterCatalog.search("", in: templates) == templates)
    }

    @Test("A list starts with its two quickest chores, then the most frequent ones")
    func startingOrder() {
        func template(_ title: String, days: Int, minutes: Int, _ mode: ScheduleMode = .rollingFromLastDone) -> StarterChoreTemplate {
            StarterChoreTemplate(
                title: title, iconSymbol: "sparkles", room: .general,
                scheduleMode: mode, intervalCount: days, estimatedMinutes: minutes
            )
        }
        let list = [
            template("Oven", days: 90, minutes: 40),
            template("Baseboards", days: 30, minutes: 1, .flexibleWhenAble),
            template("Trash", days: 14, minutes: 3),
            template("Vacuum", days: 7, minutes: 15),
            template("Mirror", days: 30, minutes: 2)
        ]
        #expect(StarterCatalogSeeder.startingOrder(of: list).map(\.title) == ["Mirror", "Trash", "Vacuum", "Baseboards", "Oven"])
    }

    @Test("A chore of one's own that version 1 saved can still be read")
    func versionOne() throws {
        let saved = """
        {"id":"old_1","title":"Old chore","iconSymbol":"sparkles","room":"general","scheduleMode":"rollingFromLastDone",\
        "intervalUnit":"days","intervalCount":7,"fixedWeekdays":[3],"energyLevel":"lowSpoons","estimatedMinutes":5,\
        "suggestedNagMinutes":60,"suggestedTier":"gentlePings","recommendedByDefault":false,"isCustom":true}
        """
        let template = try JSONDecoder().decode(StarterChoreTemplate.self, from: Data(saved.utf8))
        #expect(template.title == "Old chore")
        #expect(template.isCustom)
        #expect(template.firstStep.isEmpty)
    }
}
