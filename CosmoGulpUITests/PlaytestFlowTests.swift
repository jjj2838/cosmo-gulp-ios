import XCTest

final class PlaytestFlowTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testThumbFollowMovesTheHole() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-screenshotScreen", "game"]
        app.launch()
        let canvas = app.otherElements["gameCanvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 12) || app.buttons["pauseButton"].waitForExistence(timeout: 12))
        sleep(2)
        let before = holeX(in: app)
        // Drag on the open playfield, below the order card and above the buttons.
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.68))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.82, dy: 0.68))
        start.press(forDuration: 0.2, thenDragTo: end)
        let moved = waitUntil(timeout: 3) { self.holeX(in: app) > before + 8 }
        let after = holeX(in: app)
        XCTAssertTrue(moved, "Hole should follow a rightward thumb drag. before=\(before) after=\(after) value=\(canvasValue(in: app))")
        saveShot(named: "thumb-follow")
    }

    func testAutoplayLevelsEatGrowAndFinish() throws {
        for level in [1, 2, 5, 21, 100] {
            let app = XCUIApplication()
            app.launchArguments = ["-autoplay", "-autoplayLevel", "\(level)"]
            app.launch()
            XCTAssertTrue(app.otherElements["gameCanvas"].waitForExistence(timeout: 12) || app.buttons["pauseButton"].waitForExistence(timeout: 12))
            sleep(2)
            saveShot(named: "level-\(level)-start")

            let startRadius = metric("radius", in: app)
            XCTAssertGreaterThan(startRadius, 24, "Level \(level) start hole is too small to read or eat filler")

            let ate = waitUntil(timeout: 40) { self.metric("eaten", in: app) >= 3 }
            XCTAssertTrue(ate, "Level \(level) autoplay did not eat filler")
            saveShot(named: "level-\(level)-mid")

            let grew = waitUntil(timeout: 50) {
                self.metric("radius", in: app) > startRadius + 1.5 || self.metric("wave", in: app) >= 1
            }
            XCTAssertTrue(grew, "Level \(level) hole did not grow")
            saveShot(named: "level-\(level)-growth")

            let waveDone = waitUntil(timeout: 70) { self.metric("wave", in: app) >= 1 || self.outcome(in: app) == "won" }
            XCTAssertTrue(waveDone, "Level \(level) did not finish wave 1")

            let finished = waitUntil(timeout: 160) { self.outcome(in: app) == "won" }
            XCTAssertTrue(finished, "Level \(level) did not finish. \(app.otherElements["gameCanvas"].value ?? "")")
            saveShot(named: "level-\(level)-won")
            app.terminate()
        }
    }

    private func waitUntil(timeout: TimeInterval, predicate: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if predicate() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.4))
        }
        return predicate()
    }

    private func canvasValue(in app: XCUIApplication) -> String {
        (app.otherElements["gameCanvas"].value as? String) ?? ""
    }

    private func metric(_ key: String, in app: XCUIApplication) -> Double {
        let value = canvasValue(in: app)
        guard let part = value.split(separator: ";").first(where: { $0.hasPrefix("\(key)=") }) else { return 0 }
        return Double(part.split(separator: "=").last ?? "0") ?? 0
    }

    private func outcome(in app: XCUIApplication) -> String {
        let value = canvasValue(in: app)
        guard let part = value.split(separator: ";").first(where: { $0.hasPrefix("outcome=") }) else { return "" }
        return String(part.split(separator: "=").last ?? "")
    }

    private func holeX(in app: XCUIApplication) -> Double {
        metric("x", in: app)
    }

    private func saveShot(named name: String) {
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)

        let dir = ProcessInfo.processInfo.environment["COSMO_PLAYTEST_DIR"]
            ?? (NSTemporaryDirectory() + "cosmo-playtest")
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let url = URL(fileURLWithPath: dir).appendingPathComponent("\(name).png")
        try? shot.pngRepresentation.write(to: url)
    }
}
