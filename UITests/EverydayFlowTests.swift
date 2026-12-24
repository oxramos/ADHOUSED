import XCTest

/// Walks through the app the way people use it every day, on demo data.
final class EverydayFlowTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testEveryTabOpens() {
        launch()
        for name in ["Home", "Wins", "Today"] {
            let tab = app.tabBars.buttons[name]
            tab.tap()
            XCTAssertTrue(tab.isSelected, "\(name) didn't open")
        }
    }

    @MainActor
    private func launch(_ arguments: String...) {
        app.launchArguments = ["--demo-household", "--theme-quiet", "--light-mode"] + arguments
        app.launch()
    }
}
