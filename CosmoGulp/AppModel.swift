import Combine
import Foundation
import SwiftUI

enum AppScreen: Equatable {
    case title
    case map
    case play(Int)
}

@MainActor
final class AppModel: ObservableObject {
    @Published var screen: AppScreen = .title
    @Published var progress: PlayerProgress = .empty

    private let store: ProgressStore
    private var levelCache: [Int: LevelDefinition] = [:]
    private var recordedWins: Set<Int> = []

    init(store: ProgressStore = .shared) {
        self.store = store
        var loaded = store.load()
        loaded.normalize()
        progress = loaded
        SoundPlayer.shared.muted = loaded.muted
        if let forced = Self.screenshotScreen() {
            screen = forced
            if case .play(let id) = forced {
                Task { _ = await self.level(id: id) }
            }
        } else if let level = Self.autoplayLevel() {
            screen = .play(level)
            Task { _ = await self.level(id: level) }
        }
    }

    func refreshProgress() async {
        var loaded = await store.loadAsync()
        loaded.normalize()
        progress = loaded
        SoundPlayer.shared.muted = loaded.muted
    }

    func openTitle() {
        screen = .title
        recordedWins.removeAll()
    }

    func openMap() {
        screen = .map
        recordedWins.removeAll()
        Task { await refreshProgress() }
    }

    func startLevel(_ id: Int) {
        recordedWins.remove(id)
        screen = .play(id)
    }

    func toggleMute() {
        progress.muted.toggle()
        SoundPlayer.shared.muted = progress.muted
        let muted = progress.muted
        store.update { $0.muted = muted }
    }

    func finishWin(level: Int, stars: Int, coins: Int) {
        guard !recordedWins.contains(level) else { return }
        recordedWins.insert(level)
        store.recordWin(level: level, stars: stars, coinsEarned: coins)
        progress = store.load()
    }

    func level(id: Int) async -> LevelDefinition {
        if let cached = levelCache[id] { return cached }
        let generated = await Task.detached(priority: .userInitiated) {
            LevelGenerator.level(id: id)
        }.value
        levelCache[id] = generated
        return generated
    }

    private static func screenshotScreen() -> AppScreen? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-screenshotScreen"), args.indices.contains(index + 1) else {
            return nil
        }
        switch args[index + 1] {
        case "map": return .map
        case "game", "win", "pause": return .play(1)
        case "lesson": return .play(Self.screenshotLessonLevel())
        default: return .title
        }
    }

    var screenshotScreen: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-screenshotScreen"), args.indices.contains(index + 1) else {
            return nil
        }
        return args[index + 1]
    }

    var isScreenshotRun: Bool { screenshotScreen != nil }

    static func autoplayLevel() -> Int? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-autoplayLevel"), args.indices.contains(index + 1),
              let level = Int(args[index + 1]) else {
            return nil
        }
        return min(max(level, 1), LevelGenerator.levelCount)
    }

    var isAutoplayRun: Bool { Self.autoplayLevel() != nil }

    private static func screenshotLessonLevel() -> Int {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-screenshotLessonLevel"), args.indices.contains(index + 1),
              let level = Int(args[index + 1]) else {
            return 5
        }
        return min(max(level, 1), LevelGenerator.levelCount)
    }
}
