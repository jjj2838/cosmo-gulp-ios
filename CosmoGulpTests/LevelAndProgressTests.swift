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

    func testLevelsUseWavesAndStartTooSmallForTheOrder() {
        let early = LevelGenerator.level(id: 1)
        let boss = LevelGenerator.level(id: 10)
        let late = LevelGenerator.level(id: 40)
        XCTAssertGreaterThanOrEqual(early.waves.count, 2)
        XCTAssertGreaterThanOrEqual(boss.waves.count, 3)
        XCTAssertGreaterThanOrEqual(late.waves.count, 3)
        XCTAssertFalse(GameBalance.canEat(holeRadius: early.startHoleRadius, toy: .duck))
        XCTAssertTrue(GameBalance.canEat(holeRadius: early.startHoleRadius, toy: .crayonRed))
        XCTAssertTrue(GameBalance.canEat(holeRadius: early.startHoleRadius, toy: .ballBlue))
        XCTAssertTrue(GameBalance.canEat(holeRadius: early.startHoleRadius, toy: .blockRed))
        let lateGiant = late.waves.last?.contains { $0.kind.radius >= 50 } ?? false
        XCTAssertTrue(lateGiant)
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
