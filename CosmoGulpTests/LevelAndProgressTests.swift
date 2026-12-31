import XCTest
@testable import CosmoGulp

final class LevelAndProgressTests: XCTestCase {
    func testAllThousandLevelsAreBeatable() {
        let reports = LevelValidator.validateAll()
        let failures = reports.filter { !$0.isBeatable }
        XCTAssertEqual(reports.count, 1000)
        XCTAssertTrue(failures.isEmpty, failures.prefix(8).map { "L\($0.levelId): \($0.notes.joined(separator: ", "))" }.joined(separator: " | "))
    }

    func testLevelOneHasNoSocksAndGeneratorIsDeterministic() {
        XCTAssertEqual(LevelGenerator.level(id: 1).sockCount, 0)
        XCTAssertEqual(LevelGenerator.level(id: 42).toys, LevelGenerator.level(id: 42).toys)
        XCTAssertEqual(LevelGenerator.bossKind(for: 10), .cosmicCleanup)
        XCTAssertEqual(LevelGenerator.bossKind(for: 20), .giantToy)
    }

    func testSandboxThemeUsesSandboxArt() {
        let level = LevelGenerator.level(id: 101)
        XCTAssertEqual(level.theme, .backyardSandbox)
        XCTAssertEqual(level.theme.tallBackgroundName, "bg_sandbox")
        XCTAssertEqual(level.theme.screenBackgroundName, "bg_sandbox_screen")
    }

    func testRelaunchDoesNotWipeProgress() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("cosmo-progress-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }

        let store = ProgressStore(fileURL: url)
        store.recordWin(level: 1, stars: 3, coinsEarned: 80)
        store.recordWin(level: 2, stars: 2, coinsEarned: 40)
        store.updateAndWait { $0.muted = true }

        let relaunched = ProgressStore(fileURL: url)
        let loaded = relaunched.load()
        XCTAssertTrue(PlayerProgress.empty.isUnlocked(1))
        XCTAssertFalse(PlayerProgress.empty.isUnlocked(2))
        XCTAssertEqual(loaded.highestUnlocked, 3)
        XCTAssertEqual(loaded.stars(for: 1), 3)
        XCTAssertEqual(loaded.stars(for: 2), 2)
        XCTAssertEqual(loaded.coins, PlayerProgress.empty.coins + 120)
        XCTAssertTrue(loaded.muted)

        let again = relaunched.reloadFromDisk()
        XCTAssertEqual(again.highestUnlocked, 3)
        XCTAssertEqual(again.stars[1], 3)
    }
}
