import Foundation

enum RoomTheme: String, Codable, CaseIterable {
    case toyRoom
    case kidBedroom
    case playroom
    case attic
    case backyardSandbox
    case spaceRoom

    var displayName: String {
        switch self {
        case .toyRoom: return "Toy Room"
        case .kidBedroom: return "Kid Bedroom"
        case .playroom: return "Playroom"
        case .attic: return "Attic"
        case .backyardSandbox: return "Backyard Sandbox"
        case .spaceRoom: return "Space Room"
        }
    }

    var tallBackgroundName: String {
        switch self {
        case .toyRoom: return "bg_toyroom"
        case .kidBedroom: return "bg_bedroom"
        case .playroom: return "bg_playroom"
        case .attic: return "bg_attic"
        case .backyardSandbox: return "bg_sandbox"
        case .spaceRoom: return "bg_space"
        }
    }

    var screenBackgroundName: String {
        switch self {
        case .toyRoom: return "bg_toyroom_screen"
        case .kidBedroom: return "bg_bedroom_screen"
        case .playroom: return "bg_playroom_screen"
        case .attic: return "bg_attic_screen"
        case .backyardSandbox: return "bg_sandbox_screen"
        case .spaceRoom: return "bg_space_screen"
        }
    }

    /// Natural tall-map aspect (height / width) from the approved background art.
    var tallAspect: Double {
        switch self {
        case .toyRoom, .backyardSandbox: return 3580.0 / 1440.0
        case .kidBedroom: return 4560.0 / 1440.0
        case .playroom: return 3792.0 / 1440.0
        case .attic: return 3888.0 / 1440.0
        case .spaceRoom: return 3032.0 / 1440.0
        }
    }

    static func theme(forLevel id: Int) -> RoomTheme {
        let index = ((max(id, 1) - 1) / 25) % allCases.count
        return allCases[index]
    }
}

enum BossKind: String, Codable {
    case cosmicCleanup
    case giantToy

    var title: String {
        switch self {
        case .cosmicCleanup: return "Cosmic Cleanup"
        case .giantToy: return "Giant Toy"
        }
    }
}

struct OrderItem: Codable, Hashable {
    var kind: ToyKind
    var count: Int
}

struct PlacedToy: Codable, Hashable {
    var id: Int
    var kind: ToyKind
    var x: Double
    var y: Double
}

struct LevelDefinition: Codable {
    var id: Int
    var theme: RoomTheme
    var boss: BossKind?
    var lessonTitle: String?
    var lessonBody: String?
    var mapWidth: Double
    var mapHeight: Double
    var mapScale: Double
    var startHole: Double
    var growth: Double
    var timer: Double
    var sockCount: Int
    var fillerCount: Int
    /// Each wave is one of Zib's orders. The level is won after the last wave.
    var waves: [[OrderItem]]
    var toys: [PlacedToy]

    var startHoleRadius: Double { GameBalance.holeRadius(normalized: startHole) }

    /// Flattened order across every wave, used for placement and copy counts.
    var order: [OrderItem] {
        var counts: [ToyKind: Int] = [:]
        var kinds: [ToyKind] = []
        for wave in waves {
            for item in wave {
                if counts[item.kind] == nil { kinds.append(item.kind) }
                counts[item.kind, default: 0] += item.count
            }
        }
        return kinds.map { OrderItem(kind: $0, count: counts[$0] ?? 0) }
    }

    var orderTotal: Int { waves.reduce(0) { $0 + $1.reduce(0) { $0 + $1.count } } }

    var cleanableToyCount: Int { toys.filter { !$0.kind.isHated }.count }
}
