import Foundation

struct LevelValidationReport {
    var levelId: Int
    var missingOrderCopies: Bool
    var toysOutsideMap: Bool
    var toysOverlap: Bool
    var growthBlocked: Bool
    var startNotPlayable: Bool
    var routeFailed: Bool
    var timerTooShort: Bool
    var durationOffPace: Bool
    var timeNeeded: Double
    var minimumTimer: Double
    var notes: [String]

    var isBeatable: Bool {
        !missingOrderCopies && !toysOutsideMap && !toysOverlap && !growthBlocked && !startNotPlayable && !routeFailed && !timerTooShort && !durationOffPace
    }
}

enum LevelValidator {
    static func validate(_ level: LevelDefinition) -> LevelValidationReport {
        var notes: [String] = []

        var missing = false
        if level.waves.isEmpty || level.waves.contains(where: \.isEmpty) {
            missing = true
            notes.append("Level has an empty order wave")
        }
        for item in level.order {
            let have = level.toys.filter { $0.kind == item.kind }.count
            if have < item.count {
                missing = true
                notes.append("Need \(item.count) \(item.kind.rawValue), found \(have)")
            }
        }

        var outside = false
        for toy in level.toys {
            let r = toy.kind.radius
            if toy.x - r < -0.5 || toy.y - r < -0.5 || toy.x + r > level.mapWidth + 0.5 || toy.y + r > level.mapHeight + 0.5 {
                outside = true
                notes.append("Toy \(toy.id) sits outside the map")
                break
            }
        }

        var overlap = false
        outer: for i in level.toys.indices {
            for j in level.toys.indices where j > i {
                let a = level.toys[i]
                let b = level.toys[j]
                let dx = a.x - b.x
                let dy = a.y - b.y
                let minDist = a.kind.radius + b.kind.radius + 1.5
                if dx * dx + dy * dy < minDist * minDist {
                    overlap = true
                    notes.append("Toys \(a.id) and \(b.id) overlap")
                    break outer
                }
            }
        }

        let startRadius = level.startHoleRadius
        let starterReady = ToyKind.allCases.contains { kind in
            kind.radius <= GameBalance.starterFillerMaxRadius && GameBalance.canEat(holeRadius: startRadius, toy: kind)
        } && GameBalance.canEat(holeRadius: startRadius, toy: .crayonRed)
            && GameBalance.canEat(holeRadius: startRadius, toy: .ballBlue)
            && GameBalance.canEat(holeRadius: startRadius, toy: .blockRed)
        let firstWave = level.waves.first ?? []
        let firstWaveLocked = !firstWave.isEmpty && firstWave.allSatisfy { !GameBalance.canEat(holeRadius: startRadius, toy: $0.kind) }
        let startPlayable = starterReady && firstWaveLocked
        if !starterReady {
            notes.append("Small filler is not eatable at level start")
        }
        if !firstWaveLocked {
            notes.append("First-wave order is already eatable at level start")
        }

        let growthOK = canUnlockOrder(level)
        if !growthOK {
            notes.append("Ordered toys never become eatable from achievable growth")
        }

        let route = simulateSafeRoute(level)
        if !route.finished {
            notes.append("No sock-free route finishes the order")
        }

        let minimum = route.timeNeeded * 1.18 + 10
        let timerShort = level.timer + 0.001 < minimum
        if timerShort {
            notes.append(String(format: "Timer %.1f < required %.1f", level.timer, minimum))
        }

        let band = durationBand(for: level.id)
        let durationOff = route.finished && (route.timeNeeded < band.lowerBound || route.timeNeeded > band.upperBound)
        if durationOff {
            notes.append(String(format: "Simulated %.1fs outside %.0f-%.0fs", route.timeNeeded, band.lowerBound, band.upperBound))
        }

        return LevelValidationReport(
            levelId: level.id,
            missingOrderCopies: missing,
            toysOutsideMap: outside,
            toysOverlap: overlap,
            growthBlocked: !growthOK,
            startNotPlayable: !startPlayable,
            routeFailed: !route.finished,
            timerTooShort: timerShort,
            durationOffPace: durationOff,
            timeNeeded: route.timeNeeded,
            minimumTimer: minimum,
            notes: notes
        )
    }

    static func durationBand(for id: Int) -> ClosedRange<Double> {
        if id <= 20 { return 45...90 }
        return 90...150
    }

    static func validateAll(_ levels: [LevelDefinition] = LevelGenerator.allLevels()) -> [LevelValidationReport] {
        levels.map(validate)
    }

    /// Each wave must become eatable using only filler and earlier waves.
    private static func canUnlockOrder(_ level: LevelDefinition) -> Bool {
        var radius = level.startHoleRadius
        var bag = level.toys.filter { !$0.kind.isHated }
        for (index, wave) in level.waves.enumerated() {
            let future = Set(level.waves.suffix(from: index + 1).flatMap { $0.map(\.kind) })
            var progressed = true
            while progressed {
                progressed = false
                let blocked = wave.contains { !GameBalance.canEat(holeRadius: radius, toy: $0.kind) }
                guard blocked else { break }
                var reserved: [ToyKind: Int] = [:]
                for item in wave { reserved[item.kind, default: 0] += item.count }
                if let idx = bag.firstIndex(where: { toy in
                    guard GameBalance.canEat(holeRadius: radius, toy: toy.kind), !future.contains(toy.kind) else { return false }
                    let left = bag.filter { $0.kind == toy.kind }.count
                    return left > (reserved[toy.kind] ?? 0)
                }) {
                    let toy = bag.remove(at: idx)
                    radius = GameBalance.grownRadius(current: radius, toy: toy.kind, growth: level.growth)
                    progressed = true
                }
            }
            if wave.contains(where: { !GameBalance.canEat(holeRadius: radius, toy: $0.kind) }) {
                return false
            }
            for item in wave {
                for _ in 0..<item.count {
                    guard let idx = bag.firstIndex(where: { $0.kind == item.kind }) else { return false }
                    let toy = bag.remove(at: idx)
                    radius = GameBalance.grownRadius(current: radius, toy: toy.kind, growth: level.growth)
                }
            }
        }
        return true
    }

    private struct RouteResult {
        var finished: Bool
        var timeNeeded: Double
    }

    /// Greedy route through every wave. Future-wave toys stay locked, and socks are skipped.
    private static func simulateSafeRoute(_ level: LevelDefinition) -> RouteResult {
        var radius = level.startHoleRadius
        var remaining = level.toys
        var x = level.mapWidth * 0.5
        var y = level.mapHeight * 0.28
        var time = 0.0
        var steps = 0
        let maxSteps = level.toys.count + 12

        for (index, wave) in level.waves.enumerated() {
            var need: [ToyKind: Int] = [:]
            for item in wave { need[item.kind, default: 0] += item.count }
            let future = Set(level.waves.suffix(from: index + 1).flatMap { $0.map(\.kind) })

            func waveOpen() -> Bool { need.values.contains { $0 > 0 } }

            while waveOpen() && steps < maxSteps {
                steps += 1
                let eatable = remaining.filter { toy in
                    guard !toy.kind.isHated, GameBalance.canEat(holeRadius: radius, toy: toy.kind) else { return false }
                    if (need[toy.kind] ?? 0) > 0 { return true }
                    return !future.contains(toy.kind)
                }
                guard !eatable.isEmpty else {
                    return RouteResult(finished: false, timeNeeded: time + 999)
                }

                let waveReady = wave.allSatisfy { GameBalance.canEat(holeRadius: radius, toy: $0.kind) }
                let orderedEatable = eatable.filter { (need[$0.kind] ?? 0) > 0 }
                let pool = (waveReady && !orderedEatable.isEmpty) ? orderedEatable : eatable.filter { (need[$0.kind] ?? 0) == 0 }
                let choices = pool.isEmpty ? eatable : pool
                let target = choices.min { a, b in
                    hypot(a.x - x, a.y - y) < hypot(b.x - x, b.y - y)
                }!

                let dist = hypot(target.x - x, target.y - y)
                time += dist / GameBalance.playSpeed + GameBalance.eatSeconds
                x = target.x
                y = target.y
                remaining.removeAll { $0.id == target.id }
                radius = GameBalance.grownRadius(current: radius, toy: target.kind, growth: level.growth)
                if let left = need[target.kind], left > 0 {
                    need[target.kind] = left - 1
                }
            }

            if waveOpen() {
                return RouteResult(finished: false, timeNeeded: time + 999)
            }
            time += 1.1 // Zib's happy beat before the next order
        }

        return RouteResult(finished: true, timeNeeded: time)
    }
}
