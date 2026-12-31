import Foundation

enum LevelGenerator {
    static let levelCount = 1000

    static func level(id: Int) -> LevelDefinition {
        let clamped = min(max(id, 1), levelCount)
        var rng = Mulberry32(seed: Mulberry32.seed(forLevel: clamped))
        let spec = clamped <= 20 ? handTuned(clamped) : generatedSpec(clamped, rng: &rng)
        var level = place(spec, rng: &rng)
        repair(&level, rng: &rng)
        return level
    }

    static func allLevels() -> [LevelDefinition] {
        (1...levelCount).map(level(id:))
    }

    // MARK: - Specs

    private struct Spec {
        var id: Int
        var theme: RoomTheme
        var boss: BossKind?
        var lessonTitle: String?
        var lessonBody: String?
        var mapScale: Double
        var startHole: Double
        var growth: Double
        var socks: Int
        var filler: Int
        var waves: [[OrderItem]]
        var baseTimer: Double
    }

    private static func handTuned(_ id: Int) -> Spec {
        let theme = RoomTheme.theme(forLevel: id)
        switch id {
        case 1:
            return Spec(id: 1, theme: theme, boss: nil,
                        lessonTitle: "Steer and grow",
                        lessonBody: "Drag to steer. Eat small toys first so the ducks fit.",
                        mapScale: 1.78, startHole: 0.262, growth: 0.46, socks: 0, filler: 34,
                        waves: [
                            [OrderItem(kind: .duck, count: 3)],
                            [OrderItem(kind: .car, count: 2)],
                            [OrderItem(kind: .teddy, count: 1)]
                        ], baseTimer: 80)
        case 2:
            return Spec(id: 2, theme: theme, boss: nil,
                        lessonTitle: "Next order",
                        lessonBody: "Finish this card. Zib smiles and brings the next order.",
                        mapScale: 1.74, startHole: 0.262, growth: 0.46, socks: 0, filler: 34,
                        waves: [
                            [OrderItem(kind: .duck, count: 3)],
                            [OrderItem(kind: .car, count: 2)],
                            [OrderItem(kind: .teddy, count: 1)]
                        ], baseTimer: 86)
        case 3:
            return Spec(id: 3, theme: theme, boss: nil,
                        lessonTitle: "Hated socks",
                        lessonBody: "Skip socks. Eating one costs 5 seconds and breaks the combo.",
                        mapScale: 1.92, startHole: 0.262, growth: 0.44, socks: 3, filler: 38,
                        waves: [
                            [OrderItem(kind: .duck, count: 4)],
                            [OrderItem(kind: .car, count: 2)],
                            [OrderItem(kind: .teddy, count: 1)]
                        ], baseTimer: 84)
        case 4:
            return Spec(id: 4, theme: theme, boss: nil,
                        lessonTitle: "Combo time",
                        lessonBody: "Eat ordered toys back-to-back. Combos add seconds.",
                        mapScale: 1.78, startHole: 0.262, growth: 0.46, socks: 3, filler: 36,
                        waves: [
                            [OrderItem(kind: .duck, count: 3), OrderItem(kind: .car, count: 2)],
                            [OrderItem(kind: .car, count: 3)],
                            [OrderItem(kind: .teddy, count: 1)]
                        ], baseTimer: 88)
        case 5:
            return Spec(id: 5, theme: theme, boss: nil,
                        lessonTitle: "Grow bigger",
                        lessonBody: "Most orders start too big. Munch filler until the hole grows.",
                        mapScale: 1.78, startHole: 0.262, growth: 0.46, socks: 3, filler: 36,
                        waves: [
                            [OrderItem(kind: .duck, count: 3)],
                            [OrderItem(kind: .car, count: 2)],
                            [OrderItem(kind: .teddy, count: 2)]
                        ], baseTimer: 90)
        case 6:
            return Spec(id: 6, theme: theme, boss: nil,
                        lessonTitle: "Size tiers",
                        lessonBody: "The hole grows small, then medium, then large. The camera pulls back.",
                        mapScale: 1.78, startHole: 0.262, growth: 0.46, socks: 3, filler: 36,
                        waves: [
                            [OrderItem(kind: .duck, count: 3)],
                            [OrderItem(kind: .teddy, count: 2)],
                            [OrderItem(kind: .robot, count: 1)]
                        ], baseTimer: 92)
        case 7:
            return Spec(id: 7, theme: theme, boss: nil,
                        lessonTitle: "Explore the room",
                        lessonBody: "Toys are spread out. Travel the room and keep munching.",
                        mapScale: 1.80, startHole: 0.262, growth: 0.46, socks: 4, filler: 38,
                        waves: [
                            [OrderItem(kind: .duck, count: 4)],
                            [OrderItem(kind: .car, count: 3)],
                            [OrderItem(kind: .teddy, count: 1)]
                        ], baseTimer: 94)
        case 8:
            return Spec(id: 8, theme: theme, boss: nil,
                        lessonTitle: "Clean the room",
                        lessonBody: "Stars use time left and how much of the room you cleaned.",
                        mapScale: 1.80, startHole: 0.262, growth: 0.46, socks: 4, filler: 38,
                        waves: [
                            [OrderItem(kind: .duck, count: 3)],
                            [OrderItem(kind: .car, count: 3)],
                            [OrderItem(kind: .teddy, count: 1)]
                        ], baseTimer: 94)
        case 9:
            return Spec(id: 9, theme: theme, boss: nil,
                        lessonTitle: "Keep the combo",
                        lessonBody: "A sock or a snack break resets the combo streak.",
                        mapScale: 1.80, startHole: 0.262, growth: 0.46, socks: 4, filler: 38,
                        waves: [
                            [OrderItem(kind: .duck, count: 3)],
                            [OrderItem(kind: .car, count: 3)],
                            [OrderItem(kind: .teddy, count: 2)]
                        ], baseTimer: 96)
        case 10:
            return Spec(id: 10, theme: theme, boss: .cosmicCleanup,
                        lessonTitle: "Boss: Cosmic Cleanup",
                        lessonBody: "Four orders. Grow through each card, then finish the big toys.",
                        mapScale: 1.92, startHole: 0.262, growth: 0.46, socks: 5, filler: 46,
                        waves: [
                            [OrderItem(kind: .duck, count: 4)],
                            [OrderItem(kind: .car, count: 3)],
                            [OrderItem(kind: .teddy, count: 2)],
                            [OrderItem(kind: .robot, count: 1), OrderItem(kind: .blockBlue, count: 3)]
                        ], baseTimer: 108)
        case 11:
            return Spec(id: 11, theme: theme, boss: nil, lessonTitle: nil, lessonBody: nil,
                        mapScale: 1.82, startHole: 0.262, growth: 0.46, socks: 4, filler: 38,
                        waves: [
                            [OrderItem(kind: .duck, count: 3), OrderItem(kind: .car, count: 2)],
                            [OrderItem(kind: .car, count: 3)],
                            [OrderItem(kind: .robot, count: 1)]
                        ], baseTimer: 98)
        case 12:
            return Spec(id: 12, theme: theme, boss: nil, lessonTitle: nil, lessonBody: nil,
                        mapScale: 1.82, startHole: 0.262, growth: 0.46, socks: 4, filler: 38,
                        waves: [
                            [OrderItem(kind: .duck, count: 3)],
                            [OrderItem(kind: .car, count: 3)],
                            [OrderItem(kind: .teddy, count: 2)]
                        ], baseTimer: 100)
        case 13:
            return Spec(id: 13, theme: theme, boss: nil, lessonTitle: nil, lessonBody: nil,
                        mapScale: 1.82, startHole: 0.262, growth: 0.46, socks: 4, filler: 38,
                        waves: [
                            [OrderItem(kind: .duck, count: 4)],
                            [OrderItem(kind: .blockYellow, count: 3)],
                            [OrderItem(kind: .rainbow, count: 1)]
                        ], baseTimer: 102)
        case 14:
            return Spec(id: 14, theme: theme, boss: nil, lessonTitle: nil, lessonBody: nil,
                        mapScale: 1.84, startHole: 0.262, growth: 0.46, socks: 4, filler: 40,
                        waves: [
                            [OrderItem(kind: .duck, count: 3)],
                            [OrderItem(kind: .car, count: 3)],
                            [OrderItem(kind: .teddy, count: 2), OrderItem(kind: .robot, count: 1)]
                        ], baseTimer: 104)
        case 15:
            return Spec(id: 15, theme: theme, boss: nil, lessonTitle: nil, lessonBody: nil,
                        mapScale: 1.84, startHole: 0.262, growth: 0.46, socks: 5, filler: 40,
                        waves: [
                            [OrderItem(kind: .duck, count: 4)],
                            [OrderItem(kind: .car, count: 3)],
                            [OrderItem(kind: .blockArch, count: 1)]
                        ], baseTimer: 104)
        case 16:
            return Spec(id: 16, theme: theme, boss: nil, lessonTitle: nil, lessonBody: nil,
                        mapScale: 1.86, startHole: 0.262, growth: 0.46, socks: 5, filler: 40,
                        waves: [
                            [OrderItem(kind: .duck, count: 3), OrderItem(kind: .car, count: 2)],
                            [OrderItem(kind: .car, count: 3)],
                            [OrderItem(kind: .teddy, count: 2)]
                        ], baseTimer: 106)
        case 17:
            return Spec(id: 17, theme: theme, boss: nil, lessonTitle: nil, lessonBody: nil,
                        mapScale: 1.86, startHole: 0.262, growth: 0.46, socks: 5, filler: 40,
                        waves: [
                            [OrderItem(kind: .duck, count: 3)],
                            [OrderItem(kind: .car, count: 3)],
                            [OrderItem(kind: .robot, count: 2)]
                        ], baseTimer: 106)
        case 18:
            return Spec(id: 18, theme: theme, boss: nil, lessonTitle: nil, lessonBody: nil,
                        mapScale: 1.86, startHole: 0.262, growth: 0.46, socks: 5, filler: 40,
                        waves: [
                            [OrderItem(kind: .duck, count: 4)],
                            [OrderItem(kind: .teddy, count: 2)],
                            [OrderItem(kind: .rainbow, count: 1), OrderItem(kind: .blockGreen, count: 2)]
                        ], baseTimer: 108)
        case 19:
            return Spec(id: 19, theme: theme, boss: nil, lessonTitle: nil, lessonBody: nil,
                        mapScale: 1.88, startHole: 0.262, growth: 0.46, socks: 5, filler: 42,
                        waves: [
                            [OrderItem(kind: .duck, count: 4)],
                            [OrderItem(kind: .car, count: 3)],
                            [OrderItem(kind: .robot, count: 2)]
                        ], baseTimer: 110)
        default:
            return Spec(id: 20, theme: theme, boss: .giantToy,
                        lessonTitle: "Boss: Giant Toy",
                        lessonBody: "Grow to the last size tier, then swallow the toy chest.",
                        mapScale: 1.78, startHole: 0.262, growth: 0.48, socks: 5, filler: 40,
                        waves: [
                            [OrderItem(kind: .duck, count: 4)],
                            [OrderItem(kind: .car, count: 3)],
                            [OrderItem(kind: .teddy, count: 2)],
                            [OrderItem(kind: .chest, count: 1)]
                        ], baseTimer: 118)
        }
    }

    private static func generatedSpec(_ id: Int, rng: inout Mulberry32) -> Spec {
        let t = Double(id - 21) / Double(levelCount - 21)
        let mapScale = lerp(1.95, 2.35, t)
        let startHole = 0.262
        let growth = lerp(0.44, 0.42, t)
        var socks = Int((lerp(5.0, 9.0, t)).rounded())
        var filler = Int((lerp(46.0, 64.0, t)).rounded())
        let boss = bossKind(for: id)
        if boss != nil {
            socks += 2
            filler += 8
        }

        let waveCount = boss == nil ? 3 : 4
        var waves: [[OrderItem]] = []
        waves.append(earlyWave(t: t, rng: &rng))
        if waveCount >= 3 {
            waves.append(midWave(t: t, rng: &rng))
        }
        waves.append(lateWave(t: t, boss: boss, rng: &rng))
        if waveCount == 4 {
            waves.append(bossWave(boss: boss, rng: &rng))
        }

        let timer = lerp(118, 150, t) + (boss == nil ? 0 : 10)
        return Spec(
            id: id,
            theme: RoomTheme.theme(forLevel: id),
            boss: boss,
            lessonTitle: boss?.title,
            lessonBody: boss == .cosmicCleanup ? "Four orders. Keep growing and clear every card." : (boss == .giantToy ? "Reach the last size tier, then swallow the giant toy." : nil),
            mapScale: boss == nil ? mapScale : min(2.15, mapScale + 0.06),
            startHole: startHole,
            growth: growth,
            socks: socks,
            filler: filler,
            waves: waves,
            baseTimer: timer
        )
    }

    private static func earlyWave(t: Double, rng: inout Mulberry32) -> [OrderItem] {
        let kind = rng.pick([ToyKind.duck, .car])
        let count = kind == .car ? 2 : 3
        return [OrderItem(kind: kind, count: count)]
    }

    private static func midWave(t: Double, rng: inout Mulberry32) -> [OrderItem] {
        let pool: [ToyKind] = t < 0.35 ? [.car, .teddy, .blockBlue] : [.teddy, .robot, .car, .rainbow]
        let kind = rng.pick(pool)
        let count = kind.radius >= 37 ? 1 : 2
        return [OrderItem(kind: kind, count: count)]
    }

    private static func lateWave(t: Double, boss: BossKind?, rng: inout Mulberry32) -> [OrderItem] {
        let kind = rng.pick(ToyKind.largeToys)
        return [OrderItem(kind: kind, count: 1)]
    }

    private static func bossWave(boss: BossKind?, rng: inout Mulberry32) -> [OrderItem] {
        if boss == .giantToy {
            return [OrderItem(kind: rng.pick(ToyKind.largeToys), count: 1)]
        }
        return [
            OrderItem(kind: .teddy, count: 2),
            OrderItem(kind: .robot, count: 1)
        ]
    }

    static func bossKind(for id: Int) -> BossKind? {
        guard id % 10 == 0 else { return nil }
        return ((id / 10) % 2 == 1) ? .cosmicCleanup : .giantToy
    }

    // MARK: - Placement

    private static func place(_ spec: Spec, rng: inout Mulberry32) -> LevelDefinition {
        let width = GameBalance.mapWidth * spec.mapScale
        let height = max(GameBalance.mapWidth * spec.theme.tallAspect, 920) * spec.mapScale
        var toys: [PlacedToy] = []
        var nextId = 1

        func add(_ kind: ToyKind, count: Int, spread: Double) {
            for _ in 0..<count {
                let point = freePoint(in: toys, width: width, height: height, radius: kind.radius, spread: spread, rng: &rng)
                toys.append(PlacedToy(id: nextId, kind: kind, x: point.x, y: point.y))
                nextId += 1
            }
        }

        for wave in spec.waves {
            for item in wave {
                add(item.kind, count: item.count + 1, spread: 64)
            }
        }
        add(.sock, count: spec.socks, spread: 22)

        var fillerLeft = spec.filler
        while fillerLeft > 0 {
            let kind = rng.pick(ToyKind.smallFillers)
            add(kind, count: 1, spread: 12)
            fillerLeft -= 1
        }

        let largest = spec.waves.flatMap { $0.map(\.kind.radius) }.max() ?? 22
        if largest > GameBalance.holeRadius(normalized: spec.startHole) * GameBalance.eatFit {
            add(.crayonRed, count: 4, spread: 14)
            add(.ballBlue, count: 3, spread: 14)
            add(.blockYellow, count: 2, spread: 14)
        }
        if largest >= 33 {
            add(.car, count: 2, spread: 16)
            add(.blockGreen, count: 2, spread: 14)
        }
        if largest >= 37 {
            add(.teddy, count: 2, spread: 18)
            add(.robot, count: 1, spread: 18)
        }
        if largest >= 50 {
            add(.teddy, count: 2, spread: 18)
            add(.robot, count: 1, spread: 18)
            add(.rainbow, count: 1, spread: 18)
        }

        return LevelDefinition(
            id: spec.id,
            theme: spec.theme,
            boss: spec.boss,
            lessonTitle: spec.lessonTitle,
            lessonBody: spec.lessonBody,
            mapWidth: width,
            mapHeight: height,
            mapScale: spec.mapScale,
            startHole: spec.startHole,
            growth: spec.growth,
            timer: spec.baseTimer,
            sockCount: spec.socks,
            fillerCount: spec.filler,
            waves: spec.waves,
            toys: toys
        )
    }

    private static func freePoint(
        in toys: [PlacedToy],
        width: Double,
        height: Double,
        radius: Double,
        spread: Double,
        rng: inout Mulberry32
    ) -> (x: Double, y: Double) {
        let marginX = 36.0 + radius
        let marginY = 70.0 + radius

        func clear(_ x: Double, _ y: Double, gap: Double) -> Bool {
            toys.allSatisfy { other in
                let dx = other.x - x
                let dy = other.y - y
                let minDist = other.kind.radius + radius + gap
                return dx * dx + dy * dy >= minDist * minDist
            }
        }

        for _ in 0..<80 {
            let x = marginX + rng.nextDouble() * max(1, width - marginX * 2)
            let y = marginY + rng.nextDouble() * max(1, height - marginY * 2)
            if clear(x, y, gap: spread) { return (x, y) }
        }

        // Relax spacing, but never place a toy on top of another.
        for gap in [spread * 0.5, 8.0, 4.0, 2.0, 0.5] {
            for _ in 0..<120 {
                let x = marginX + rng.nextDouble() * max(1, width - marginX * 2)
                let y = marginY + rng.nextDouble() * max(1, height - marginY * 2)
                if clear(x, y, gap: gap) { return (x, y) }
            }
            let step = max(16.0, radius + gap)
            var y = marginY
            while y <= height - marginY {
                var x = marginX
                while x <= width - marginX {
                    if clear(x, y, gap: gap) { return (x, y) }
                    x += step
                }
                y += step
            }
        }

        // Map is packed; nudge from the start corner until the toy clears every neighbor.
        var x = marginX
        var y = marginY
        for _ in 0..<400 {
            if clear(x, y, gap: 0.5) { return (x, y) }
            x += radius + 6
            if x > width - marginX {
                x = marginX
                y += radius + 6
            }
            if y > height - marginY { y = marginY }
        }
        // Last scan with a hair of gap so a packed room still never stacks toys.
        let step = max(10.0, radius)
        var scanY = marginY
        while scanY <= height - marginY {
            var scanX = marginX
            while scanX <= width - marginX {
                if clear(scanX, scanY, gap: 0.2) { return (scanX, scanY) }
                scanX += step
            }
            scanY += step
        }
        // Prefer a far corner over stacking, then the caller can separate if needed.
        let corners = [
            (marginX, marginY),
            (width - marginX, marginY),
            (marginX, height - marginY),
            (width - marginX, height - marginY),
            (width * 0.5, height * 0.5)
        ]
        if let corner = corners.first(where: { clear($0.0, $0.1, gap: 0.2) }) {
            return corner
        }
        return (width * 0.5, height * 0.5)
    }

    private static func separateToys(_ level: inout LevelDefinition, rng: inout Mulberry32) {
        for i in level.toys.indices {
            let toy = level.toys[i]
            let others = level.toys.enumerated().compactMap { $0.offset == i ? nil : $0.element }
            let overlapping = others.contains { other in
                let dx = other.x - toy.x
                let dy = other.y - toy.y
                let minDist = other.kind.radius + toy.kind.radius + 1.5
                return dx * dx + dy * dy < minDist * minDist
            }
            guard overlapping else { continue }
            let point = freePoint(in: others, width: level.mapWidth, height: level.mapHeight, radius: toy.kind.radius, spread: 6, rng: &rng)
            level.toys[i].x = point.x
            level.toys[i].y = point.y
        }
    }

    // MARK: - Repair so every generated level is beatable

    private static func repair(_ level: inout LevelDefinition, rng: inout Mulberry32) {
        var guardCount = 0
        while guardCount < 36 {
            guardCount += 1
            let report = LevelValidator.validate(level)
            if report.isBeatable {
                level.timer = max(level.timer, report.minimumTimer + 4)
                return
            }
            if !report.routeFailed {
                level.timer = max(level.timer, report.minimumTimer)
            }
            if report.missingOrderCopies {
                for item in level.order {
                    let have = level.toys.filter { $0.kind == item.kind }.count
                    if have < item.count {
                        appendToys(&level, kind: item.kind, count: item.count - have + 1, rng: &rng)
                    }
                }
            }
            if report.toysOverlap {
                for i in level.toys.indices {
                    let toy = level.toys[i]
                    let others = level.toys.enumerated().compactMap { $0.offset == i ? nil : $0.element }
                    let point = freePoint(in: others, width: level.mapWidth, height: level.mapHeight, radius: toy.kind.radius, spread: 8, rng: &rng)
                    level.toys[i].x = point.x
                    level.toys[i].y = point.y
                }
            }
            if report.toysOutsideMap {
                for i in level.toys.indices {
                    let r = level.toys[i].kind.radius
                    level.toys[i].x = min(max(level.toys[i].x, 28 + r), level.mapWidth - 28 - r)
                    level.toys[i].y = min(max(level.toys[i].y, 48 + r), level.mapHeight - 48 - r)
                }
            }
            if report.toysOverlap || report.toysOutsideMap {
                separateToys(&level, rng: &rng)
            }
            if report.growthBlocked || report.routeFailed {
                appendToys(&level, kind: .crayonPink, count: 6, rng: &rng)
                appendToys(&level, kind: .ballPink, count: 4, rng: &rng)
                appendToys(&level, kind: .blockRed, count: 3, rng: &rng)
                if level.order.contains(where: { $0.kind.radius >= 37 }) {
                    appendToys(&level, kind: .robot, count: 2, rng: &rng)
                    appendToys(&level, kind: .rainbow, count: 1, rng: &rng)
                }
            }
            if report.durationOffPace && report.timeNeeded < LevelValidator.durationBand(for: level.id).lowerBound {
                appendToys(&level, kind: .crayonGreen, count: 4, rng: &rng)
                appendToys(&level, kind: .ballPurple, count: 3, rng: &rng)
                // Stretch the room so the route has to travel farther between orders.
                let oldWidth = level.mapWidth
                let oldHeight = level.mapHeight
                level.mapScale = min(2.45, level.mapScale + 0.08)
                level.mapWidth = GameBalance.mapWidth * level.mapScale
                level.mapHeight = max(GameBalance.mapWidth * level.theme.tallAspect, 920) * level.mapScale
                let scaleX = level.mapWidth / max(oldWidth, 1)
                let scaleY = level.mapHeight / max(oldHeight, 1)
                for i in level.toys.indices {
                    level.toys[i].x *= scaleX
                    level.toys[i].y *= scaleY
                }
            }
            if report.durationOffPace && report.timeNeeded > LevelValidator.durationBand(for: level.id).upperBound {
                trimFiller(&level, count: 10)
                level.growth = min(0.62, level.growth + 0.02)
            }
            if !report.routeFailed {
                level.timer = max(level.timer, report.minimumTimer)
            }
        }
        let finalReport = LevelValidator.validate(level)
        if !finalReport.routeFailed {
            level.timer = max(level.timer, finalReport.minimumTimer + 6)
        }
    }

    private static func trimFiller(_ level: inout LevelDefinition, count: Int) {
        let ordered = Set(level.order.map(\.kind))
        var removed = 0
        level.toys.removeAll { toy in
            guard removed < count, toy.kind.radius <= 25, !ordered.contains(toy.kind), !toy.kind.isHated else { return false }
            removed += 1
            return true
        }
    }

    private static func appendToys(_ level: inout LevelDefinition, kind: ToyKind, count: Int, rng: inout Mulberry32) {
        var nextId = (level.toys.map(\.id).max() ?? 0) + 1
        for _ in 0..<count {
            let point = freePoint(in: level.toys, width: level.mapWidth, height: level.mapHeight, radius: kind.radius, spread: 24, rng: &rng)
            level.toys.append(PlacedToy(id: nextId, kind: kind, x: point.x, y: point.y))
            nextId += 1
        }
    }

    private static func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double {
        a + (b - a) * min(max(t, 0), 1)
    }
}
