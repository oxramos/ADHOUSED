import XCTest

/// Breaks chores into small steps. A stand-in with ready answers takes the place of Apple Intelligence.
final class SmallStepsTests: AppTestCase {
    func testBreakingDownAChoreWhileItsTimerRuns() throws {
        launch("--step-writer", "--open-timer", "--chore=shower")
        tap("Break it into small steps")
        expectText("Suggested by Apple Intelligence")
        let firstStep = app.buttons["Get the sponge from under the sink"]
        XCTAssertTrue(firstStep.exists, "The steps aren't in the timer")
        try takePicture(named: "ui-small-steps-timer")

        tap("Undo")
        XCTAssertTrue(app.buttons["Break it into small steps"].waitForExistence(timeout: 5))
        XCTAssertFalse(firstStep.exists, "The steps are still in the timer")
    }

    func testCarryingOnFromAFirstStepInTheEditor() throws {
        launch("--step-writer", "--open-chore", "--chore=shower")
        tap(beginningWith: "Add a first step")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "The keyboard isn't up")
        app.typeText("Open the window")

        tap("Suggest what comes next")
        expect("The steps follow the first one") {
            field("First step", says: "Open the window")
                && field("Step 2", says: "Get the sponge from under the sink")
        }

        tap("Options for step 2")
        tap("Make it smaller")
        expect("One step became two") {
            field("Step 2", says: "Do the part at eye level") && field("Step 3", says: "Do the rest")
        }
        try takePicture(named: "ui-small-steps-editor")

        tap("Save")
        expectText("Open the window")
    }

    private func field(_ name: String, says text: String) -> Bool {
        let match = NSPredicate(format: "label == %@ AND value == %@", name, text)
        return app.descendants(matching: .any).matching(match).firstMatch.exists
    }
}
