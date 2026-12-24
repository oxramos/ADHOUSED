import XCTest

/// The icons are layered files that Xcode puts together, so a mistake in one only shows on the Home Screen.
final class AppIconTests: AppTestCase {
    func testChangingTheIcon() throws {
        launch("--open-settings-look")
        tap(beginningWith: "App icon")
        XCTAssertTrue(app.buttons["Original"].waitForExistence(timeout: 5), "The page with the icons didn't open")
        try takePictureOfTheHomeScreen(named: "ui-icon-original")
        for name in ["Linen", "Cyberpunk"] {
            app.activate()
            tap(name)
            let message = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
            if message.waitForExistence(timeout: 5) { message.buttons.firstMatch.tap() }
            XCTAssertFalse(app.alerts["The icon didn't change"].exists)
            try takePictureOfTheHomeScreen(named: "ui-icon-\(name.lowercased())")
        }
        app.activate()
        tap("Original")
    }

    private func takePictureOfTheHomeScreen(named name: String) throws {
        XCUIDevice.shared.press(.home)
        let icon = XCUIApplication(bundleIdentifier: "com.apple.springboard").icons["ADHOUSED"]
        XCTAssertTrue(icon.waitForExistence(timeout: 10), "The app isn't on the Home Screen")
        // The app shrinks into its icon first.
        RunLoop.current.run(until: .now.addingTimeInterval(1.5))
        try takePicture(named: name)
    }
}
