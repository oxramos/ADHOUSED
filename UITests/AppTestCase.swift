import XCTest

/// Launches the app with the demo home, and finds things by the words that people read or hear.
@MainActor
class AppTestCase: XCTestCase {
    lazy var app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    /// Leaves a picture of what was on the screen when something went wrong, and a list of what could be found there.
    override func tearDown() async throws {
        guard let testRun, testRun.totalFailureCount > 0 else { return }
        let test = name.filter { $0.isLetter || $0.isNumber || $0 == " " }.components(separatedBy: " ").last ?? name
        try takePicture(named: "ui-failed-\(test)")
        if let folder = Self.picturesFolder {
            let screen = XCUIApplication(bundleIdentifier: "com.apple.springboard").state == .runningForeground
                ? XCUIApplication(bundleIdentifier: "com.apple.springboard")
                : app
            try screen.debugDescription.write(
                to: folder.appending(path: "ui-failed-\(test).txt"),
                atomically: true,
                encoding: .utf8
            )
        }
    }

    /// Opens the app with a fresh demo home: two people, thirteen chores and a few weeks of history.
    func launch(_ arguments: String...) {
        launch(arguments)
    }

    func launch(_ arguments: [String]) {
        app.launchArguments = ["--demo-household", "--theme-quiet", "--light-mode"] + arguments
        app.launch()
    }

    // MARK: - Finding things

    /// The chore on the card at the top of Today.
    var choreUpNext: String? {
        let card = app.buttons["up-next"]
        guard card.exists else { return nil }
        // The title comes first, followed by when it's due and how long it takes.
        return card.label.components(separatedBy: ", ").first
    }

    /// Waits for the card on Today and returns its chore.
    func waitForChoreUpNext(file: StaticString = #filePath, line: UInt = #line) throws -> String {
        expect("A chore is up next", within: 10, file: file, line: line) { choreUpNext != nil }
        return try XCTUnwrap(choreUpNext, file: file, line: line)
    }

    /// Taps the button with this name as soon as it can be tapped. Screens underneath can have one with the same name.
    func tap(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        tap(app.buttons.matching(NSPredicate(format: "label == %@", name)), called: name, file: file, line: line)
    }

    /// Taps the first button with a name that begins like this, such as "Tomorrow", which goes on with a day and a time.
    func tap(beginningWith name: String, file: StaticString = #filePath, line: UInt = #line) {
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)), called: name, file: file, line: line)
    }

    private func tap(_ buttons: XCUIElementQuery, called name: String, file: StaticString, line: UInt) {
        XCTAssertTrue(buttons.firstMatch.waitForExistence(timeout: 10), "There is no \(name) button", file: file, line: line)
        let reachable = buttons.allElementsBoundByIndex.first(where: \.isHittable)
        // One that is further down gets scrolled to.
        (reachable ?? buttons.firstMatch).tap()
    }

    /// Waits until the words are on the screen.
    func expectText(_ words: String, file: StaticString = #filePath, line: UInt = #line) {
        let text = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 5), "Nothing says \(words)", file: file, line: line)
    }

    /// Waits until something is true.
    func expect(
        _ expectation: String,
        within seconds: TimeInterval = 5,
        file: StaticString = #filePath,
        line: UInt = #line,
        _ condition: () -> Bool
    ) {
        let deadline = Date.now.addingTimeInterval(seconds)
        while !condition() {
            guard Date.now < deadline else {
                XCTFail("Waited \(Int(seconds)) seconds in vain: \(expectation)", file: file, line: line)
                return
            }
            RunLoop.current.run(until: .now.addingTimeInterval(0.1))
        }
    }

    // MARK: - Pictures

    /// Where the build server collects its pictures.
    private static var picturesFolder: URL? {
        ProcessInfo.processInfo.environment["SCREENSHOTS_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }
    }

    /// Takes a picture of the whole screen. It goes to the folder that the build server collects its pictures from, or
    /// else to the results of the test.
    func takePicture(named name: String) throws {
        let picture = XCUIScreen.main.screenshot()
        if let folder = Self.picturesFolder {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try picture.pngRepresentation.write(to: folder.appending(path: "\(name).png"))
        } else {
            let attachment = XCTAttachment(screenshot: picture)
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }
}
