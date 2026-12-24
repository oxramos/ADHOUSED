import XCTest

/// Walks through the app the way people use it every day.
final class EverydayFlowTests: AppTestCase {
    func testEveryTabOpens() {
        launch()
        for name in ["Home", "Wins", "Today"] {
            let tab = app.tabBars.buttons[name]
            tab.tap()
            XCTAssertTrue(tab.isSelected, "\(name) didn't open")
        }
    }

    func testFinishingAChoreAndTakingItBack() throws {
        launch()
        let chore = try waitForChoreUpNext()

        tap("Done")
        expectText("\(chore) done")
        expect("The next chore moves up") { choreUpNext != nil && choreUpNext != chore }

        tap("Undo")
        expect("\(chore) is up next again") { choreUpNext == chore }
    }

    func testPuttingAChoreOffAndTakingItBack() throws {
        launch()
        let chore = try waitForChoreUpNext()

        tap("Not today")
        tap(beginningWith: "Tomorrow")
        expectText("\(chore) is back tomorrow")
        expect("The next chore moves up") { choreUpNext != nil && choreUpNext != chore }

        tap("Undo")
        expect("\(chore) is up next again") { choreUpNext == chore }
    }

    /// The field is ready for the next chore after each one, so several can go in without touching the screen.
    func testAddingChoresInOneGo() {
        launch()
        app.tabBars.buttons["Add"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "The keyboard isn't up")

        app.typeText("Descale the kettle every 2 weeks 10 min")
        tap("Add chore")
        XCTAssertTrue(app.buttons["Undo adding Descale the kettle"].waitForExistence(timeout: 5))

        app.typeText("Sweep the porch\n")
        XCTAssertTrue(app.buttons["Undo adding Sweep the porch"].waitForExistence(timeout: 5))

        tap("Undo adding Descale the kettle")
        XCTAssertTrue(app.buttons["Undo adding Descale the kettle"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Undo adding Sweep the porch"].exists)
    }

    func testTimerFromStartToFinish() throws {
        launch()
        let chore = try waitForChoreUpNext()

        tap(beginningWith: "Start ")
        XCTAssertTrue(app.buttons["Time left"].waitForExistence(timeout: 5), "The timer didn't open")
        tap("Pause")
        XCTAssertTrue(app.buttons["Resume"].waitForExistence(timeout: 5))

        // Closing it leaves the timer above the tab bar.
        tap("Close and keep the timer running")
        tap("Resume timer")
        XCTAssertTrue(app.buttons["Pause timer"].waitForExistence(timeout: 5))

        tap(beginningWith: "\(chore) timer")
        XCTAssertTrue(app.buttons["Time left"].waitForExistence(timeout: 5), "The timer didn't open again")
        tap("Done")
        tap("That's it for now")
        expect("The next chore moves up") { choreUpNext != nil && choreUpNext != chore }
        XCTAssertFalse(app.buttons["Pause timer"].exists, "The timer is still running")
    }

    func testFirstLaunchLeadsToAFirstChore() throws {
        app.launchArguments = ["--reset", "--theme-quiet", "--light-mode"]
        app.launch()
        tap("Continue")
        tap("Just me")
        expectText("Pick a few chores")
        tap("Continue")
        tap("Not now")
        tap("Show me my first chore")
        _ = try waitForChoreUpNext()
    }
}
