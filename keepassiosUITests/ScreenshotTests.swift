import XCTest

/// Captures the App Store screenshots from a demo database
/// (-UITestDemoData). Each screenshot is kept in the result bundle as an
/// attachment named after the screen; the screenshots workflow exports
/// them. Not part of the regular test run's assertions beyond reaching
/// each screen.
final class ScreenshotTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// The launch tests run in every orientation and can leave the shared
    /// simulator in landscape, where the keyboard covers the fields.
    override func setUp() async throws {
        await MainActor.run { XCUIDevice.shared.orientation = .portrait }
    }

    @MainActor
    func testAppStoreScreenshots() throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "-UITest", "-UITestReset", "-UITestDemoData",
            "-autoFillPromptDismissed", "YES",
        ]
        app.launch()
        let row = app.buttons["library.database.Personal"]
        XCTAssertTrue(row.waitForExistence(timeout: 30), "The demo database wasn't created")
        row.swipeLeft()
        let remove = app.buttons["library.remove"]
        XCTAssertTrue(remove.waitForExistence(timeout: 5))
        capture("2-Swipe")
        remove.tap()
        let confirm = app.buttons["Remove Personal"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        capture("3-Confirm")
        let cancel = app.buttons["Cancel"].firstMatch
        if cancel.exists {
            cancel.tap()
        } else {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)).tap()
        }
        XCTAssertTrue(confirm.waitForNonExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1)
        if remove.exists {
            row.swipeRight()
        }
        row.press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["Remove from Library"].waitForExistence(timeout: 5))
        capture("4-Menu")
    }

    /// Keeps a screenshot of the whole screen in the result bundle.
    @MainActor
    private func capture(_ name: String) {
        // Let animations and the keyboard settle.
        Thread.sleep(forTimeInterval: 1)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
