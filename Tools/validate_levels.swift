import Foundation

@main
enum ValidateLevels {
    static func main() {
        let started = Date()
        let levels = LevelGenerator.allLevels()
        var failed = 0
        var worstSlack = Double.greatestFiniteMagnitude
        var worstId = 1

        for level in levels {
            let report = LevelValidator.validate(level)
            let slack = level.timer - report.minimumTimer
            if slack < worstSlack {
                worstSlack = slack
                worstId = level.id
            }
            if !report.isBeatable {
                failed += 1
                print("FAIL level \(level.id): \(report.notes.joined(separator: "; "))")
            }
        }

        let elapsed = Date().timeIntervalSince(started)
        print("Validated \(levels.count) levels in \(String(format: "%.2f", elapsed))s")
        print("Failures: \(failed)")
        print(String(format: "Tightest timer slack: level %d (%.2fs)", worstId, worstSlack))

        // Spot-check determinism and the difficulty curve.
        let a = LevelGenerator.level(id: 21)
        let b = LevelGenerator.level(id: 21)
        if a.toys != b.toys || a.order != b.order {
            print("FAIL: level 21 is not deterministic")
            failed += 1
        }
        let lateIntro = LevelGenerator.level(id: 20)
        let firstGen = LevelGenerator.level(id: 21)
        if firstGen.orderTotal + 1 < lateIntro.orderTotal && firstGen.sockCount < lateIntro.sockCount {
            print("WARN: level 21 looks easier than level 20")
        }
        print("Level 1 socks: \(LevelGenerator.level(id: 1).sockCount)")
        print("Level 10 boss: \(LevelGenerator.level(id: 10).boss?.rawValue ?? "none")")
        print("Level 20 boss: \(LevelGenerator.level(id: 20).boss?.rawValue ?? "none")")
        print("Level 100 theme: \(LevelGenerator.level(id: 100).theme.rawValue) bg=\(LevelGenerator.level(id: 100).theme.tallBackgroundName)")
        print("Level 126 theme: \(LevelGenerator.level(id: 126).theme.rawValue) bg=\(LevelGenerator.level(id: 126).theme.tallBackgroundName)")

        let samples = [1, 5, 10, 20, 50, 100, 250, 500, 1000]
        for id in samples {
            let level = LevelGenerator.level(id: id)
            let report = LevelValidator.validate(level)
            print(String(format: "Level %d: waves %d, sim %.1fs, timer %.1fs", id, level.waves.count, report.timeNeeded, level.timer))
        }
        let early = levels.filter { $0.id <= 20 }.map { LevelValidator.validate($0).timeNeeded }
        let later = levels.filter { $0.id > 20 }.map { LevelValidator.validate($0).timeNeeded }
        func median(_ values: [Double]) -> Double {
            let sorted = values.sorted()
            return sorted[sorted.count / 2]
        }
        print(String(format: "Early median sim %.1fs (min %.1f, max %.1f)", median(early), early.min() ?? 0, early.max() ?? 0))
        print(String(format: "Later median sim %.1fs (min %.1f, max %.1f)", median(later), later.min() ?? 0, later.max() ?? 0))

        if failed > 0 {
            exit(1)
        }
        print("All 1000 levels are beatable.")
    }
}
