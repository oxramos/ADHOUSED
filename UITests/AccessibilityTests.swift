import XCTest

/// Runs checks of the Accessibility Inspector on every screen: whether everything has a name that says what it is, and
/// is large enough to tap.
///
/// Its other checks report what isn't wrong here. They measure contrast through glass bars and the dimmed screen behind
/// a sheet, and take text that moved out of a sheet as it grew for text that didn't grow. `ThemeLegibilityTests` checks
/// the contrast of every theme, and the build server takes pictures at the largest text sizes.
final class AccessibilityTests: AppTestCase {
    override func setUp() async throws {
        // One look at a screen lists everything that's wrong with it.
        continueAfterFailure = true
    }

    func testToday() throws { try check() }
    func testHome() throws { try check("--tab-home") }
    func testRoom() throws { try check("--tab-home", "--open-room") }
    func testWins() throws { try check("--tab-wins") }
    func testQuickAdd() throws { try check("--open-add") }
    func testCatalog() throws { try check("--open-catalog") }
    func testChore() throws { try check("--open-chore") }
    func testEditor() throws { try check("--open-editor") }
    func testNotToday() throws { try check("--open-not-today") }
    func testHelpMeChoose() throws { try check("--open-choose") }
    func testTimer() throws { try check("--open-timer") }
    func testCheckIn() throws { try check("--open-check-in") }
    func testBreaks() throws { try check("--open-breaks") }
    func testSharing() throws { try check("--open-sharing") }
    func testSettings() throws { try check("--open-settings") }

    private func check(_ arguments: String..., file: StaticString = #filePath, line: UInt = #line) throws {
        launch(arguments)
        // Time for a sheet to slide in and for numbers to count up.
        RunLoop.current.run(until: .now.addingTimeInterval(2))
        try app.performAccessibilityAudit(for: [.hitRegion, .sufficientElementDescription, .trait]) { issue in
            let subject = issue.element.map { "\($0.elementType.rawValue) \"\($0.label)\" at \($0.frame)" } ?? "the screen"
            XCTFail("\(issue.compactDescription): \(subject)", file: file, line: line)
            return true
        }
    }
}
