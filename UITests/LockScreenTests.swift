import XCTest

/// Uses the app from outside: from the Lock Screen and the Dynamic Island.
final class LockScreenTests: AppTestCase {
    private lazy var system = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    func testTimerOnTheLockScreen() throws {
        launch("--open-timer")
        XCTAssertTrue(app.buttons["Time left"].waitForExistence(timeout: 10), "The timer didn't open")

        XCUIDevice.shared.press(.home)
        pause()
        try takePicture(named: "ui-island-timer")
        openIsland()
        try takePicture(named: "ui-island-timer-open")

        lockAndWake()
        try takePicture(named: "ui-lock-screen-timer")
        XCTAssertTrue(
            button("Pause the timer for").waitForExistence(timeout: 10),
            "The timer isn't on the Lock Screen"
        )
    }

    func testFinishingAChoreFromTheLockScreen() throws {
        launch("--around-the-clock")
        _ = try waitForChoreUpNext()

        lockAndWake()
        try takePicture(named: "ui-lock-screen-today")
        let done = button("Mark ")
        XCTAssertTrue(done.waitForExistence(timeout: 10), "Today isn't on the Lock Screen")

        // Undo is only offered for eight seconds, and XCTest can wait a minute for the Lock Screen to stand still. What
        // lasts is that the next chore takes this one's place and the progress goes up.
        let sameChore = system.buttons[done.label]
        sameChore.tap()
        // The Lock Screen of the simulator can miss a touch right after it lit up.
        if !sameChore.waitForNonExistence(timeout: 5) {
            try takePicture(named: "ui-lock-screen-today-missed")
            sameChore.tap()
        }
        let progress = system.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "1 of ")).firstMatch
        XCTAssertTrue(progress.waitForExistence(timeout: 10), "Nothing was finished")
        XCTAssertFalse(sameChore.exists, "The finished chore is still up")
        try takePicture(named: "ui-lock-screen-today-done")
    }

    // MARK: - The iPhone itself

    /// The buttons of a Live Activity say which chore they're for, such as "Mark Take out the trash done".
    private func button(_ beginning: String) -> XCUIElement {
        system.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", beginning)).firstMatch
    }

    /// Locks the iPhone and lights up its screen again, without unlocking it.
    private func lockAndWake() {
        let button = NSSelectorFromString("pressLockButton")
        XCUIDevice.shared.perform(button)
        pause()
        XCUIDevice.shared.perform(button)
        // The screen lights up slowly.
        for _ in 1...3 { pause() }
        // iOS asks this once for each app.
        let allow = system.buttons["Allow"].firstMatch
        if allow.exists { allow.tap() }
    }

    private func openIsland() {
        system.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.03)).press(forDuration: 1)
        pause()
    }

    /// Gives an animation of the system time to end.
    private func pause() {
        RunLoop.current.run(until: .now.addingTimeInterval(1.5))
    }
}
