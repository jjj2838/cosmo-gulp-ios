import Foundation

struct LevelValidationReport {
    var levelId: Int
    var missingOrderCopies: Bool
    var toysOutsideMap: Bool
    var growthBlocked: Bool
    var routeFailed: Bool
    var timerTooShort: Bool
    var timeNeeded: Double
    var minimumTimer: Double
    var notes: [String]

    var isBeatable: Bool {
        !missingOrderCopies && !toysOutsideMap && !growthBlocked && !routeFailed && !timerTooShort
    }
}

enum LevelValidator {
    static func validate(_ level: LevelDefinition) -> LevelValidationReport {
        var notes: [String] = []

        var missing = false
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

        let growthOK = canUnlockOrder(level)
        if !growthOK {
            notes.append("Ordered toys never become eatable from achievable growth")
        }

        let route = simulateSafeRoute(level)
        if !route.finished {
            notes.append("No sock-free route finishes the order")
        }

        let minimum = route.timeNeeded * 1.12 + 8
        let timerShort = level.timer + 0.001 < minimum
        if timerShort {
            notes.append(String(format: "Timer %.1f < required %.1f", level.timer, minimum))
        }

        return LevelValidationReport(
            levelId: level.id,
            missingOrderCopies: missing,
            toysOutsideMap: outside,
            growthBlocked: !growthOK,
            routeFailed: !route.finished,
            timerTooShort: timerShort,
            timeNeeded: route.timeNeeded,
            minimumTimer: minimum,
            notes: notes
        )
    }

    static func validateAll(_ levels: [LevelDefinition] = LevelGenerator.allLevels()) -> [LevelValidationReport] {
        levels.map(validate)
    }

    /// Eat every currently fitting non-sock toy until no more growth is possible.
    private static func canUnlockOrder(_ level: LevelDefinition) -> Bool {
        var radius = level.startHoleRadius
        var remaining = level.toys.filter { !$0.kind.isHated }
        var progressed = true
        while progressed {
            progressed = false
            if let idx = remaining.firstIndex(where: { GameBalance.canEat(holeRadius: radius, toy: $0.kind) }) {
                let toy = remaining.remove(at: idx)
                radius = GameBalance.grownRadius(current: radius, toy: toy.kind, growth: level.growth)
                progressed = true
            }
        }
        return level.order.allSatisfy { GameBalance.canEat(holeRadius: radius, toy: $0.kind) }
    }

    private struct RouteResult {
        var finished: Bool
        var timeNeeded: Double
    }

    /// Greedy nearest-neighbor route that never eats socks.
    private static func simulateSafeRoute(_ level: LevelDefinition) -> RouteResult {
        var radius = level.startHoleRadius
        var remaining = level.toys
        var need: [ToyKind: Int] = [:]
        for item in level.order { need[item.kind, default: 0] += item.count }

        var x = level.mapWidth * 0.5
        var y = level.mapHeight * 0.28
        var time = 0.0
        var steps = 0
        let maxSteps = level.toys.count + 8

        func orderOpen() -> Bool { need.values.contains { $0 > 0 } }

        while orderOpen() && steps < maxSteps {
            steps += 1
            let eatable = remaining.filter { GameBalance.canEat(holeRadius: radius, toy: $0.kind) && !$0.kind.isHated }
            guard !eatable.isEmpty else {
                return RouteResult(finished: false, timeNeeded: time + 999)
            }

            let orderedEatable = eatable.filter { (need[$0.kind] ?? 0) > 0 }
            let pool = orderedEatable.isEmpty ? eatable : orderedEatable
            let target = pool.min { a, b in
                hypot(a.x - x, a.y - y) < hypot(b.x - x, b.y - y)
            }!

            let dist = hypot(target.x - x, target.y - y)
            time += dist / GameBalance.holeSpeed + GameBalance.eatSeconds
            x = target.x
            y = target.y
            remaining.removeAll { $0.id == target.id }
            radius = GameBalance.grownRadius(current: radius, toy: target.kind, growth: level.growth)
            if let left = need[target.kind], left > 0 {
                need[target.kind] = left - 1
            }
        }

        return RouteResult(finished: !orderOpen(), timeNeeded: time)
    }
}
