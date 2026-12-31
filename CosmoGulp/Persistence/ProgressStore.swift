import Foundation

struct PlayerProgress: Codable, Equatable {
    var highestUnlocked: Int
    var stars: [Int: Int]
    var coins: Int
    var muted: Bool
    var magnetStock: Int

    static let empty = PlayerProgress(
        highestUnlocked: 1,
        stars: [:],
        coins: 1250,
        muted: false,
        magnetStock: 3
    )

    func stars(for level: Int) -> Int {
        stars[level] ?? 0
    }

    func isUnlocked(_ level: Int) -> Bool {
        level <= max(1, highestUnlocked)
    }

    mutating func normalize() {
        highestUnlocked = min(max(1, highestUnlocked), LevelGenerator.levelCount)
        coins = max(0, coins)
        magnetStock = max(0, magnetStock)
    }
}

/// Disk-backed progress. Reads and writes stay off the main thread.
final class ProgressStore: @unchecked Sendable {
    static let shared = ProgressStore()

    private let queue = DispatchQueue(label: "com.jjj2838.cosmogulp.progress", qos: .utility)
    private let fileURL: URL
    private var cached: PlayerProgress

    init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            let dir = folder.appendingPathComponent("CosmoGulp", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            self.fileURL = dir.appendingPathComponent("progress.json")
        }
        var loaded = Self.read(from: self.fileURL) ?? .empty
        loaded.normalize()
        cached = loaded
    }

    func load() -> PlayerProgress {
        queue.sync { cached }
    }

    func loadAsync() async -> PlayerProgress {
        await withCheckedContinuation { continuation in
            queue.async {
                continuation.resume(returning: self.cached)
            }
        }
    }

    func update(_ mutate: @escaping (inout PlayerProgress) -> Void) {
        queue.async {
            mutate(&self.cached)
            self.persistLocked()
        }
    }

    func updateAndWait(_ mutate: (inout PlayerProgress) -> Void) {
        queue.sync {
            mutate(&cached)
            persistLocked()
        }
    }

    func recordWin(level: Int, stars: Int, coinsEarned: Int) {
        updateAndWait { progress in
            let best = max(progress.stars[level] ?? 0, stars)
            progress.stars[level] = best
            progress.coins += coinsEarned
            progress.highestUnlocked = max(progress.highestUnlocked, min(LevelGenerator.levelCount, level + 1))
        }
    }

    /// Reloads from disk, matching a cold app launch.
    func reloadFromDisk() -> PlayerProgress {
        queue.sync {
            var loaded = Self.read(from: fileURL) ?? cached
            loaded.normalize()
            cached = loaded
            return cached
        }
    }

    private func persistLocked() {
        do {
            let data = try JSONEncoder().encode(cached)
            let tmp = fileURL.appendingPathExtension("tmp")
            try data.write(to: tmp, options: .atomic)
            if FileManager.default.fileExists(atPath: fileURL.path) {
                _ = try FileManager.default.replaceItemAt(fileURL, withItemAt: tmp)
            } else {
                try FileManager.default.moveItem(at: tmp, to: fileURL)
            }
        } catch {
            // Keep the in-memory cache even if a write fails.
        }
    }

    private static func read(from url: URL) -> PlayerProgress? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(PlayerProgress.self, from: data)
    }
}
