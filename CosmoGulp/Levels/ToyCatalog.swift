import Foundation

enum ToyKind: String, CaseIterable, Codable, Hashable {
    case ballBlue = "toy_ball_blue"
    case ballPink = "toy_ball_pink"
    case ballPurple = "toy_ball_purple"
    case bed = "toy_bed"
    case blockArch = "toy_block_arch"
    case blockBlue = "toy_block_blue"
    case blockGreen = "toy_block_green"
    case blockPurple = "toy_block_purple"
    case blockRed = "toy_block_red"
    case blockTriangle = "toy_block_triangle"
    case blockYellow = "toy_block_yellow"
    case car = "toy_car"
    case chest = "toy_chest"
    case crayonGreen = "toy_crayon_green"
    case crayonPink = "toy_crayon_pink"
    case crayonPurple = "toy_crayon_purple"
    case crayonRed = "toy_crayon_red"
    case dollhouse = "toy_dollhouse"
    case duck = "toy_duck"
    case rainbow = "toy_rainbow_stacker"
    case robot = "toy_robot"
    case sock = "toy_sock"
    case teddy = "toy_teddy"

    var displayName: String {
        switch self {
        case .ballBlue: return "Blue Ball"
        case .ballPink: return "Pink Ball"
        case .ballPurple: return "Purple Ball"
        case .bed: return "Toy Bed"
        case .blockArch: return "Arch Block"
        case .blockBlue: return "Blue Block"
        case .blockGreen: return "Green Block"
        case .blockPurple: return "Purple Block"
        case .blockRed: return "Red Block"
        case .blockTriangle: return "Triangle"
        case .blockYellow: return "Yellow Block"
        case .car: return "Car"
        case .chest: return "Toy Chest"
        case .crayonGreen: return "Green Crayon"
        case .crayonPink: return "Pink Crayon"
        case .crayonPurple: return "Purple Crayon"
        case .crayonRed: return "Red Crayon"
        case .dollhouse: return "Dollhouse"
        case .duck: return "Duck"
        case .rainbow: return "Rainbow"
        case .robot: return "Robot"
        case .sock: return "Sock"
        case .teddy: return "Teddy"
        }
    }

    var shortName: String {
        switch self {
        case .duck: return "ducks"
        case .car: return "cars"
        case .teddy: return "teddies"
        case .sock: return "socks"
        default: return displayName.lowercased() + "s"
        }
    }

    /// Collision radius in world points. The hole eats a toy when hole radius exceeds this.
    var radius: Double {
        switch self {
        case .crayonGreen, .crayonPink, .crayonPurple, .crayonRed: return 15
        case .ballBlue, .ballPink, .ballPurple: return 18
        case .sock: return 20
        case .duck: return 29
        case .blockBlue, .blockGreen, .blockPurple, .blockRed, .blockYellow: return 24
        case .blockTriangle: return 25
        case .car: return 32
        case .teddy: return 33
        case .robot: return 37
        case .rainbow: return 41
        case .blockArch: return 44
        case .chest: return 52
        case .dollhouse: return 58
        case .bed: return 64
        }
    }

    var isHated: Bool { self == .sock }

    var isOrderable: Bool { self != .sock }

    var isSmallFiller: Bool { radius <= 27 }

    var orderIconName: String {
        switch self {
        case .duck: return "icon_order_duck"
        case .car: return "icon_order_car"
        case .teddy: return "icon_order_teddy"
        case .sock: return "icon_order_sock"
        default: return rawValue
        }
    }

    static let smallFillers: [ToyKind] = [
        .crayonRed, .crayonPink, .crayonGreen, .crayonPurple,
        .ballBlue, .ballPink, .ballPurple,
        .duck, .blockRed, .blockBlue, .blockGreen, .blockYellow, .blockPurple,
        .blockTriangle
    ]

    static let mediumToys: [ToyKind] = [.teddy, .robot, .rainbow, .blockArch]
    static let largeToys: [ToyKind] = [.chest, .dollhouse, .bed]

    static let orderPoolEarly: [ToyKind] = [.duck, .car, .teddy, .ballBlue, .blockRed, .crayonPink]
    static let orderPoolMid: [ToyKind] = [
        .duck, .car, .teddy, .robot, .ballPink, .ballPurple, .blockBlue, .blockYellow,
        .crayonRed, .rainbow, .blockArch
    ]
    static let orderPoolLate: [ToyKind] = ToyKind.allCases.filter(\.isOrderable)
}

enum GameBalance {
    /// World units: hole radius = normalizedStartHole * holeScale.
    static let holeScale: Double = 100
    static let mapWidth: Double = 390
    static let baseMapHeight: Double = 860
    /// Gameplay and route validation share this cruise speed, in map points per second.
    static let holeSpeed: Double = 168
    static let eatSeconds: Double = 0.32
    static let sockPenalty: Double = 5
    static let eatFit: Double = 0.98

    static func holeRadius(normalized: Double) -> Double {
        normalized * holeScale
    }

    /// Crayons, balls, and small blocks must fit at level start.
    static let starterFillerMaxRadius: Double = 25

    static func grownRadius(current: Double, toy: ToyKind, growth: Double) -> Double {
        // Enough growth that a short snack run unlocks the first ordered toy.
        current + max(0.16, toy.radius * growth * 0.022)
    }

    static func canEat(holeRadius: Double, toy: ToyKind) -> Bool {
        toy.radius <= holeRadius * eatFit
    }

    /// Typical thumb-follow pace used by the level simulation, in map points per second.
    static let playSpeed: Double = 210
    static let mediumTierRadius: Double = 34
    static let largeTierRadius: Double = 50
    /// Reference playfield width used to frame the camera. Larger rooms scroll past this window.
    static let framedMapWidth: Double = 390

    static func sizeTier(for holeRadius: Double) -> Int {
        if holeRadius >= largeTierRadius { return 2 }
        if holeRadius >= mediumTierRadius { return 1 }
        return 0
    }

    static func stars(timeLeft: Double, timer: Double, cleaned: Double) -> Int {
        let ratio = timeLeft / max(timer, 1)
        var stars = ratio >= 0.42 ? 3 : (ratio >= 0.18 ? 2 : 1)
        if cleaned >= 0.82 { stars = min(3, stars + 1) }
        if cleaned >= 0.95 && ratio >= 0.12 { stars = 3 }
        return stars
    }
}
