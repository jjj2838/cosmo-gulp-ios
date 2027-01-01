import Combine
import Foundation
import SwiftUI

enum AlienMood: String {
    case neutral
    case happy
    case annoyed

    var imageName: String {
        switch self {
        case .neutral: return "alien_neutral"
        case .happy: return "alien_happy"
        case .annoyed: return "alien_annoyed"
        }
    }

    /// Width / height of the approved alien art.
    var cardAspect: CGFloat {
        switch self {
        case .neutral: return 397.0 / 640.0
        case .happy: return 402.0 / 640.0
        case .annoyed: return 420.0 / 610.0
        }
    }

    /// Normalized rect of the blank card Zib is holding, origin at the top-left.
    var cardRect: CGRect {
        switch self {
        case .neutral: return CGRect(x: 0.18, y: 0.51, width: 0.64, height: 0.35)
        case .happy: return CGRect(x: 0.18, y: 0.54, width: 0.64, height: 0.32)
        case .annoyed: return CGRect(x: 0.17, y: 0.56, width: 0.66, height: 0.32)
        }
    }
}

enum LevelOutcome: Equatable {
    case playing
    case won(stars: Int, coins: Int)
    case lost
}

struct OrderProgress: Identifiable, Equatable {
    var id: String { kind.rawValue }
    var kind: ToyKind
    var remaining: Int
    var total: Int
}

@MainActor
final class GameBridge: ObservableObject {
    @Published var timeLeft: Double = 0
    @Published var timerTotal: Double = 1
    @Published var order: [OrderProgress] = []
    @Published var waveIndex: Int = 0
    @Published var waveCount: Int = 1
    @Published var cleanedRatio: Double = 0
    @Published var combo: Int = 0
    @Published var mood: AlienMood = .neutral
    @Published var paused = false
    @Published var outcome: LevelOutcome = .playing
    @Published var magnetsLeft: Int = 3
    @Published var orderUpAvailable = true
    @Published var lessonTitle: String?
    @Published var lessonBody: String?
    @Published var showLesson = false
    @Published var coins: Int = 0
    @Published var levelId: Int = 1
    @Published var themeName: String = ""
    @Published var bossTitle: String?
    @Published var eatenCount: Int = 0
    @Published var holeRadius: Double = 0
    @Published var holeViewX: Double = 0
    @Published var holeWorldX: Double = 0

    var scene: GameScene?

    func bind(level: LevelDefinition, coins: Int, magnets: Int) {
        levelId = level.id
        themeName = level.theme.displayName
        bossTitle = level.boss?.title
        timeLeft = level.timer
        timerTotal = level.timer
        let first = level.waves.first ?? []
        order = first.map { OrderProgress(kind: $0.kind, remaining: $0.count, total: $0.count) }
        waveIndex = 0
        waveCount = max(1, level.waves.count)
        cleanedRatio = 0
        combo = 0
        mood = .neutral
        paused = false
        outcome = .playing
        magnetsLeft = magnets
        orderUpAvailable = true
        lessonTitle = level.lessonTitle
        lessonBody = level.lessonBody
        let args = ProcessInfo.processInfo.arguments
        let screenshotScreen: String? = {
            guard let index = args.firstIndex(of: "-screenshotScreen"), args.indices.contains(index + 1) else { return nil }
            return args[index + 1]
        }()
        let autoplay = args.contains("-autoplay") || args.contains("-autoplayLevel")
        let hideLesson = screenshotScreen == "game" || screenshotScreen == "win" || screenshotScreen == "pause" || autoplay
        showLesson = level.lessonTitle != nil && !hideLesson
        eatenCount = 0
        holeRadius = level.startHoleRadius
        holeViewX = 0
        self.coins = coins
    }
}
