import XCTest

final class ScreenshotFlowTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testCaptureTitleMapAndGameplay() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-screenshotScreen", "title"]
        app.launch()
        XCTAssertTrue(app.images["titleLogo"].waitForExistence(timeout: 8) || app.buttons["playButton"].waitForExistence(timeout: 8))
        saveShot(named: "title")

        app.terminate()
        app.launchArguments = ["-screenshotScreen", "map"]
        app.launch()
        XCTAssertTrue(app.otherElements["levelMap"].waitForExistence(timeout: 8) || app.buttons["level-1"].waitForExistence(timeout: 8))
        saveShot(named: "level-map")

        app.terminate()
        app.launchArguments = ["-screenshotScreen", "game"]
        app.launch()
        XCTAssertTrue(app.otherElements["gameCanvas"].waitForExistence(timeout: 10) || app.buttons["pauseButton"].waitForExistence(timeout: 10))
        sleep(2)
        saveShot(named: "gameplay")
    }

    private func saveShot(named name: String) {
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
