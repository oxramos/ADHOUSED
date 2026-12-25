import Foundation
import Testing
@testable import ADHOUSEDCore

@Suite("The fonts that come with the app")
struct FontTests {
    @Test("Every font is there under its own name", arguments: [
        ADHOUSEDFontRegistry.omarchyDisplayPostScript,
        ADHOUSEDFontRegistry.jetBrainsRegular,
        ADHOUSEDFontRegistry.jetBrainsMedium,
        ADHOUSEDFontRegistry.jetBrainsSemiBold,
        ADHOUSEDFontRegistry.jetBrainsBold,
        ADHOUSEDFontRegistry.jetBrainsExtraBold
    ])
    func registered(name: String) {
        #expect(ADHOUSEDFontRegistry.isFontAvailable(name))
    }

    @Test("Block letters only get characters they have", arguments: [
        ("Big Boss’s Chores — Quiet!", "BIG BOSS'S CHORES - QUIET!"),
        ("Café “Zoë” · today", "CAFE \"ZOE\" / TODAY"),
        ("🧺", "CHORES")
    ])
    func blockLetters(text: String, letters: String) {
        #expect(ADHOUSEDFontRegistry.sanitizeForOmarchyDisplay(text) == letters)
    }
}
