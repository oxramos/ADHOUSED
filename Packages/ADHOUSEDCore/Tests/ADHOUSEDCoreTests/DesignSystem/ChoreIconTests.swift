import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("Chore icons")
struct ChoreIconTests {
    @Test("System symbols have an Omarchy glyph that shows the same thing", arguments: [
        ("dishwasher.fill", "dishes"),
        ("omarchy:ghost", "ghost"),
        ("omarchy:prism", "prism"),
        ("house.fill", "terminal_home")
    ])
    func glyphs(icon: String, glyph: String) {
        #expect(ChoreIconCatalog.mappedOmarchyGlyphKey(for: icon) == glyph)
    }

    @Test("Icons that aren't system symbols become one where nothing else fits", arguments: [
        ("omarchy:cat", "cat.fill"),
        ("emoji:🪴", "sparkles"),
        ("bed.double.fill", "bed.double.fill")
    ])
    func symbols(icon: String, symbol: String) {
        #expect(ChoreIconCatalog.fallbackSystemSymbol(for: icon) == symbol)
    }

    @Test("No icon is offered twice, and rooms and built-in chores use icons that can be drawn")
    func complete() {
        let choices = ChoreIconCatalog.allChoices.map(\.id)
        #expect(Set(choices).count == choices.count)
        for icon in RoomCategory.allCases.map(\.omarchyIconKey) + StarterCatalog.allTemplates.map(\.iconSymbol) {
            #expect(!ChoreIconCatalog.fallbackSystemSymbol(for: icon).contains(":"))
        }
        for room in RoomCategory.allCases {
            #expect(ChoreIconCatalog.mappedOmarchyGlyphKey(for: room.symbolName) != nil, "\(room.title)")
        }
    }

    @Test("Icons are found by what they show and by what they're for", arguments: [
        ("sofa", "sofa.fill"),
        ("laundry", "washer.fill"),
        ("Groceries", "cart.fill"),
        ("litter", "tray.full.fill")
    ])
    func search(query: String, icon: String) {
        #expect(ChoreIconCatalog.allChoices.filter { $0.matches(query) }.map(\.id).contains(icon))
    }
}
