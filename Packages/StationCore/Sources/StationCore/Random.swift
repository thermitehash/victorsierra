import Foundation

/// SplitMix64. One generator is stored in each case, so a seed always replays the same case.
public struct SeededRandom: RandomNumberGenerator, Codable, Equatable, Sendable {
    private var state: UInt64
    public init(seed: UInt64) { state = seed }
    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    /// 0 up to, but not including, 1.
    public mutating func unit() -> Double { Double(next() >> 11) * 0x1p-53 }
    public mutating func uniform(_ a: Double, _ b: Double) -> Double { a + (b - a) * unit() }
    public mutating func chance(_ p: Double) -> Bool { unit() < p }
    public mutating func gaussian(_ mean: Double = 0, _ sd: Double = 1) -> Double {
        let u = max(unit(), 1e-300), v = unit()
        return mean + sd * (-2 * log(u)).squareRoot() * cos(2 * .pi * v)
    }
    public mutating func pick<T>(_ a: [T]) -> T { a[min(a.count - 1, Int(unit() * Double(a.count)))] }
}
