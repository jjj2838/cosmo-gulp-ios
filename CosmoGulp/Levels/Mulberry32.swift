import Foundation

/// Deterministic 32-bit PRNG matching the validated web prototype.
struct Mulberry32 {
    private var state: UInt32

    init(seed: UInt32) {
        state = seed
    }

    /// Seed for a level id: `(id * 0x9E3779B1) >>> 0`.
    static func seed(forLevel id: Int) -> UInt32 {
        UInt32(truncatingIfNeeded: id) &* 0x9E3779B1
    }

    mutating func nextUInt32() -> UInt32 {
        state = state &+ 0x6D2B79F5
        var t = state
        t = (t ^ (t >> 15)) &* (t | 1)
        t ^= t &+ ((t ^ (t >> 7)) &* (t | 61))
        return t ^ (t >> 14)
    }

    mutating func nextDouble() -> Double {
        Double(nextUInt32()) / 4_294_967_296.0
    }

    mutating func nextInt(_ range: Range<Int>) -> Int {
        guard range.count > 0 else { return range.lowerBound }
        return range.lowerBound + Int(nextDouble() * Double(range.count))
    }

    mutating func nextInt(in closed: ClosedRange<Int>) -> Int {
        nextInt(closed.lowerBound..<(closed.upperBound + 1))
    }

    mutating func chance(_ probability: Double) -> Bool {
        nextDouble() < probability
    }

    mutating func pick<T>(_ items: [T]) -> T {
        items[nextInt(0..<items.count)]
    }

    mutating func shuffle<T>(_ items: inout [T]) {
        guard items.count > 1 else { return }
        for i in stride(from: items.count - 1, through: 1, by: -1) {
            let j = nextInt(0..<(i + 1))
            items.swapAt(i, j)
        }
    }
}
