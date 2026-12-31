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
        var order: [OrderItem]
        var baseTimer: Double
    }

    private static func handTuned(_ id: Int) -> Spec {
        let theme = RoomTheme.theme(forLevel: id)
        switch id {
        case 1:
            return Spec(id: 1, theme: theme, boss: nil,
                        lessonTitle: "Steer the hole",
                        lessonBody: "Drag to steer. The hole stays above your thumb. Eat the 3 ducks!",
                        mapScale: 1.00, startHole: 0.46, growth: 0.54, socks: 0, filler: 8,
                        order: [OrderItem(kind: .duck, count: 3)], baseTimer: 75)
        case 2:
            return Spec(id: 2, theme: theme, boss: nil,
                        lessonTitle: "Zib's order",
                        lessonBody: "Fill every line on the card before time runs out.",
                        mapScale: 1.02, startHole: 0.45, growth: 0.53, socks: 0, filler: 10,
                        order: [OrderItem(kind: .duck, count: 3), OrderItem(kind: .car, count: 2)],
                        baseTimer: 80)
        case 3:
            return Spec(id: 3, theme: theme, boss: nil,
                        lessonTitle: "Hated socks",
                        lessonBody: "Skip socks. Eating one costs 5 seconds and breaks the combo.",
                        mapScale: 1.03, startHole: 0.45, growth: 0.52, socks: 2, filler: 10,
                        order: [OrderItem(kind: .duck, count: 4)], baseTimer: 78)
        case 4:
            return Spec(id: 4, theme: theme, boss: nil,
                        lessonTitle: "Combo time",
                        lessonBody: "Eat ordered toys back-to-back. Combos add seconds.",
                        mapScale: 1.04, startHole: 0.44, growth: 0.52, socks: 2, filler: 12,
                        order: [OrderItem(kind: .duck, count: 5), OrderItem(kind: .car, count: 2)],
                        baseTimer: 82)
        case 5:
            return Spec(id: 5, theme: theme, boss: nil,
                        lessonTitle: "Grow bigger",
                        lessonBody: "Small toys grow the hole so bigger orders fit.",
                        mapScale: 1.05, startHole: 0.40, growth: 0.51, socks: 2, filler: 14,
                        order: [OrderItem(kind: .teddy, count: 2), OrderItem(kind: .duck, count: 3)],
                        baseTimer: 88)
        case 6:
            return Spec(id: 6, theme: theme, boss: nil,
                        lessonTitle: "Bigger toys",
                        lessonBody: "Teddies and robots wobble until the hole is large enough.",
                        mapScale: 1.06, startHole: 0.40, growth: 0.50, socks: 2, filler: 15,
                        order: [OrderItem(kind: .teddy, count: 2), OrderItem(kind: .robot, count: 1), OrderItem(kind: .car, count: 2)],
                        baseTimer: 92)
        case 7:
            return Spec(id: 7, theme: theme, boss: nil,
                        lessonTitle: "Longer room",
                        lessonBody: "The floor is taller than the screen. Steer to explore.",
                        mapScale: 1.12, startHole: 0.41, growth: 0.50, socks: 3, filler: 16,
                        order: [OrderItem(kind: .duck, count: 4), OrderItem(kind: .car, count: 3), OrderItem(kind: .teddy, count: 1)],
                        baseTimer: 96)
        case 8:
            return Spec(id: 8, theme: theme, boss: nil,
                        lessonTitle: "Mixed cleanup",
                        lessonBody: "Read the card, then gulp only what Zib asked for.",
                        mapScale: 1.10, startHole: 0.41, growth: 0.50, socks: 3, filler: 16,
                        order: [OrderItem(kind: .ballBlue, count: 3), OrderItem(kind: .blockRed, count: 3), OrderItem(kind: .duck, count: 2)],
                        baseTimer: 94)
        case 9:
            return Spec(id: 9, theme: theme, boss: nil,
                        lessonTitle: "Keep the combo",
                        lessonBody: "A sock or a snack break resets the combo streak.",
                        mapScale: 1.11, startHole: 0.40, growth: 0.49, socks: 3, filler: 17,
                        order: [OrderItem(kind: .car, count: 4), OrderItem(kind: .duck, count: 3)],
                        baseTimer: 96)
        case 10:
            return Spec(id: 10, theme: theme, boss: .cosmicCleanup,
                        lessonTitle: "Boss: Cosmic Cleanup",
                        lessonBody: "Clear a bigger mixed order. Grow as you go.",
                        mapScale: 1.18, startHole: 0.40, growth: 0.49, socks: 4, filler: 20,
                        order: [OrderItem(kind: .duck, count: 4), OrderItem(kind: .car, count: 3), OrderItem(kind: .teddy, count: 2), OrderItem(kind: .blockBlue, count: 3)],
                        baseTimer: 110)
        case 11:
            return Spec(id: 11, theme: theme, boss: nil, lessonTitle: nil, lessonBody: nil,
                        mapScale: 1.12, startHole: 0.40, growth: 0.49, socks: 3, filler: 17,
                        order: [OrderItem(kind: .robot, count: 2), OrderItem(kind: .duck, count: 3), OrderItem(kind: .crayonPink, count: 3)],
                        baseTimer: 98)
        case 12:
            return Spec(id: 12, theme: theme, boss: nil, lessonTitle: nil, lessonBody: nil,
                        mapScale: 1.13, startHole: 0.40, growth: 0.49, socks: 3, filler: 18,
                        order: [OrderItem(kind: .teddy, count: 2), OrderItem(kind: .car, count: 3), OrderItem(kind: .ballPink, count: 3)],
                        baseTimer: 100)
        case 13:
            return Spec(id: 13, theme: theme, boss: nil, lessonTitle: nil, lessonBody: nil,
                        mapScale: 1.13, startHole: 0.395, growth: 0.485, socks: 3, filler: 18,
                        order: [OrderItem(kind: .rainbow, count: 1), OrderItem(kind: .duck, count: 4), OrderItem(kind: .blockYellow, count: 3)],
                        baseTimer: 102)
        case 14:
            return Spec(id: 14, theme: theme, boss: nil, lessonTitle: nil, lessonBody: nil,
                        mapScale: 1.14, startHole: 0.395, growth: 0.485, socks: 3, filler: 18,
                        order: [OrderItem(kind: .car, count: 4), OrderItem(kind: .teddy, count: 2), OrderItem(kind: .robot, count: 1)],
                        baseTimer: 104)
        case 15:
            return Spec(id: 15, theme: theme, boss: nil, lessonTitle: nil, lessonBody: nil,
                        mapScale: 1.14, startHole: 0.39, growth: 0.48, socks: 4, filler: 19,
                        order: [OrderItem(kind: .duck, count: 4), OrderItem(kind: .blockArch, count: 1), OrderItem(kind: .car, count: 3)],
                        baseTimer: 106)
        case 16:
            return Spec(id: 16, theme: theme, boss: nil, lessonTitle: nil, lessonBody: nil,
                        mapScale: 1.15, startHole: 0.39, growth: 0.48, socks: 4, filler: 19,
                        order: [OrderItem(kind: .teddy, count: 3), OrderItem(kind: .ballPurple, count: 3), OrderItem(kind: .crayonRed, count: 3)],
                        baseTimer: 106)
        case 17:
            return Spec(id: 17, theme: theme, boss: nil, lessonTitle: nil, lessonBody: nil,
                        mapScale: 1.15, startHole: 0.39, growth: 0.48, socks: 4, filler: 19,
                        order: [OrderItem(kind: .robot, count: 2), OrderItem(kind: .car, count: 3), OrderItem(kind: .duck, count: 3)],
                        baseTimer: 108)
        case 18:
            return Spec(id: 18, theme: theme, boss: nil, lessonTitle: nil, lessonBody: nil,
                        mapScale: 1.16, startHole: 0.388, growth: 0.478, socks: 4, filler: 20,
                        order: [OrderItem(kind: .rainbow, count: 2), OrderItem(kind: .teddy, count: 2), OrderItem(kind: .blockGreen, count: 3)],
                        baseTimer: 110)
        case 19:
            return Spec(id: 19, theme: theme, boss: nil, lessonTitle: nil, lessonBody: nil,
                        mapScale: 1.16, startHole: 0.386, growth: 0.476, socks: 4, filler: 20,
                        order: [OrderItem(kind: .car, count: 4), OrderItem(kind: .duck, count: 4), OrderItem(kind: .robot, count: 2)],
                        baseTimer: 112)
        default:
            return Spec(id: 20, theme: theme, boss: .giantToy,
                        lessonTitle: "Boss: Giant Toy",
                        lessonBody: "Grow until the giant toy fits, then finish the order.",
                        mapScale: 1.20, startHole: 0.385, growth: 0.475, socks: 4, filler: 22,
                        order: [OrderItem(kind: .chest, count: 1), OrderItem(kind: .teddy, count: 2), OrderItem(kind: .car, count: 3), OrderItem(kind: .duck, count: 3)],
                        baseTimer: 120)
        }
    }

    private static func generatedSpec(_ id: Int, rng: inout Mulberry32) -> Spec {
        let t = Double(id - 21) / Double(levelCount - 21)
        // Continue from the late intro instead of restarting easier than level 20.
        let mapScale = lerp(1.18, 1.48, t)
        let startHole = lerp(0.388, 0.33, t)
        let growth = lerp(0.478, 0.40, t)
        var socks = Int((lerp(4.0, 9.0, t)).rounded())
        var filler = Int((lerp(20.0, 34.0, t)).rounded())
        var orderSize = Int((lerp(9.0, 16.0, t)).rounded())
        let boss = bossKind(for: id)
        if boss != nil {
            socks += 2
            filler += 6
            orderSize += 2
        }

        let pool: [ToyKind]
        if t < 0.28 {
            pool = ToyKind.orderPoolEarly + ToyKind.mediumToys
        } else if t < 0.62 {
            pool = ToyKind.orderPoolMid
        } else {
            pool = ToyKind.orderPoolLate
        }

        var kinds: [ToyKind] = []
        let typeCount = boss == nil ? min(4, 2 + Int(t * 3)) : min(5, 3 + Int(t * 3))
        var bag = pool
        rng.shuffle(&bag)
        for kind in bag where kinds.count < typeCount {
            if !kinds.contains(kind) { kinds.append(kind) }
        }
        if boss == .giantToy {
            let giant = rng.pick(ToyKind.largeToys)
            if !kinds.contains(giant) { kinds.append(giant) }
        }
        if kinds.isEmpty { kinds = [.duck, .car] }

        var remaining = max(orderSize, kinds.count)
        var order: [OrderItem] = kinds.map { OrderItem(kind: $0, count: 1) }
        remaining -= kinds.count
        while remaining > 0 {
            let idx = rng.nextInt(0..<order.count)
            let cap = order[idx].kind.radius >= 50 ? 2 : 5
            if order[idx].count < cap {
                order[idx].count += 1
                remaining -= 1
            } else if order.allSatisfy({ $0.count >= ($0.kind.radius >= 50 ? 2 : 5) }) {
                break
            }
        }

        let timer = lerp(108, 150, t) + (boss == nil ? 0 : 12)
        return Spec(
            id: id,
            theme: RoomTheme.theme(forLevel: id),
            boss: boss,
            lessonTitle: boss?.title,
            lessonBody: boss == .cosmicCleanup ? "A huge mixed cleanup. Keep the combo alive." : (boss == .giantToy ? "Grow large enough to swallow the giant toy." : nil),
            mapScale: boss == nil ? mapScale : min(1.55, mapScale + 0.06),
            startHole: startHole,
            growth: growth,
            socks: socks,
            filler: filler,
            order: order,
            baseTimer: timer
        )
    }

    static func bossKind(for id: Int) -> BossKind? {
        guard id % 10 == 0 else { return nil }
        return ((id / 10) % 2 == 1) ? .cosmicCleanup : .giantToy
    }

    // MARK: - Placement

    private static func place(_ spec: Spec, rng: inout Mulberry32) -> LevelDefinition {
        let width = GameBalance.mapWidth
        let height = max(width * spec.theme.tallAspect, 920) * spec.mapScale
        var toys: [PlacedToy] = []
        var nextId = 1

        func add(_ kind: ToyKind, count: Int) {
            for _ in 0..<count {
                let point = freePoint(in: toys, width: width, height: height, radius: kind.radius, rng: &rng)
                toys.append(PlacedToy(id: nextId, kind: kind, x: point.x, y: point.y))
                nextId += 1
            }
        }

        for item in spec.order {
            add(item.kind, count: item.count + 1) // spare copy so a blocked toy cannot soft-lock
        }
        add(.sock, count: spec.socks)

        var fillerLeft = spec.filler
        while fillerLeft > 0 {
            let kind = rng.pick(ToyKind.smallFillers)
            add(kind, count: 1)
            fillerLeft -= 1
        }

        // Growth ladder so large orders become eatable.
        let largestOrder = spec.order.map(\.kind.radius).max() ?? 22
        if largestOrder > GameBalance.holeRadius(normalized: spec.startHole) * GameBalance.eatFit {
            add(.crayonRed, count: 3)
            add(.ballBlue, count: 2)
            add(.duck, count: 2)
        }
        if largestOrder >= 50 {
            add(.teddy, count: 2)
            add(.robot, count: 1)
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
            order: spec.order,
            toys: toys
        )
    }

    private static func freePoint(
        in toys: [PlacedToy],
        width: Double,
        height: Double,
        radius: Double,
        rng: inout Mulberry32
    ) -> (x: Double, y: Double) {
        let marginX = 36.0 + radius
        let marginY = 70.0 + radius
        for _ in 0..<40 {
            let x = marginX + rng.nextDouble() * max(1, width - marginX * 2)
            let y = marginY + rng.nextDouble() * max(1, height - marginY * 2)
            let clear = toys.allSatisfy { other in
                let dx = other.x - x
                let dy = other.y - y
                let minDist = other.kind.radius + radius + 8
                return dx * dx + dy * dy >= minDist * minDist
            }
            if clear { return (x, y) }
        }
        let x = marginX + rng.nextDouble() * max(1, width - marginX * 2)
        let y = marginY + rng.nextDouble() * max(1, height - marginY * 2)
        return (x, y)
    }

    // MARK: - Repair so every generated level is beatable

    private static func repair(_ level: inout LevelDefinition, rng: inout Mulberry32) {
        var guardCount = 0
        while guardCount < 12 {
            guardCount += 1
            let report = LevelValidator.validate(level)
            if report.isBeatable {
                level.timer = max(level.timer, report.minimumTimer)
                return
            }
            if report.missingOrderCopies {
                for item in level.order {
                    let have = level.toys.filter { $0.kind == item.kind }.count
                    if have < item.count {
                        appendToys(&level, kind: item.kind, count: item.count - have + 1, rng: &rng)
                    }
                }
            }
            if report.toysOutsideMap {
                for i in level.toys.indices {
                    let r = level.toys[i].kind.radius
                    level.toys[i].x = min(max(level.toys[i].x, 28 + r), level.mapWidth - 28 - r)
                    level.toys[i].y = min(max(level.toys[i].y, 48 + r), level.mapHeight - 48 - r)
                }
            }
            if report.growthBlocked {
                appendToys(&level, kind: .crayonPink, count: 4, rng: &rng)
                appendToys(&level, kind: .ballPink, count: 3, rng: &rng)
                appendToys(&level, kind: .duck, count: 2, rng: &rng)
                if level.order.contains(where: { $0.kind.radius >= 50 }) {
                    appendToys(&level, kind: .teddy, count: 2, rng: &rng)
                    appendToys(&level, kind: .robot, count: 1, rng: &rng)
                }
            }
            if report.routeFailed {
                appendToys(&level, kind: .crayonGreen, count: 3, rng: &rng)
                appendToys(&level, kind: .car, count: 1, rng: &rng)
            }
            level.timer = max(level.timer, report.minimumTimer)
        }
        let finalReport = LevelValidator.validate(level)
        level.timer = max(level.timer, finalReport.minimumTimer + 6)
    }

    private static func appendToys(_ level: inout LevelDefinition, kind: ToyKind, count: Int, rng: inout Mulberry32) {
        var nextId = (level.toys.map(\.id).max() ?? 0) + 1
        for _ in 0..<count {
            let point = freePoint(in: level.toys, width: level.mapWidth, height: level.mapHeight, radius: kind.radius, rng: &rng)
            level.toys.append(PlacedToy(id: nextId, kind: kind, x: point.x, y: point.y))
            nextId += 1
        }
    }

    private static func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double {
        a + (b - a) * min(max(t, 0), 1)
    }
}
