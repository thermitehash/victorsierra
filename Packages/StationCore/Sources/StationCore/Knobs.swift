import Foundation

/// The two knobs beside the radio's screen: what a tap on minus or plus does, and what the readout says.
public enum RadioKnob: String, CaseIterable, Sendable {
    case volume, squelch

    public var name: String { self == .volume ? "Volume" : "Squelch" }
    /// As printed on the set.
    public var mark: String { self == .volume ? "VOL" : "SQL" }

    /// Ten steps from one end to the other.
    public static let steps = 10
    /// The step a setting is nearest to. This is the number on the readout.
    public static func step(_ value: Double) -> Int { Int((min(max(value, 0), 1) * Double(steps)).rounded()) }
    /// The setting after a tap on plus (1) or minus (-1). A setting between two steps goes to a whole one.
    public static func moved(_ value: Double, by taps: Int) -> Double { Double(min(max(step(value) + taps, 0), steps)) / Double(steps) }
    /// The setting after a finger has turned the knob: up or to the right turns it up.
    public static func turned(_ start: Double, right: Double, down: Double) -> Double { min(max(start - down / 130 + right / 260, 0), 1) }

    /// One line on what this setting does.
    public func note(_ value: Double) -> String {
        let n = Self.step(value)
        switch self {
        case .volume: return n == 0 ? "Off. Calls still show as text." : n == Self.steps ? "As loud as it goes." : "How loud calls are."
        case .squelch:
            if Squelch.isOpen(value) { return "Open. Static between calls, but no weak call is missed." }
            return n < 6 ? "Closed just past the static. Nearly every call is heard." : n < 9 ? "Tight. Weak calls are cut off." : "Very tight. Only strong calls are heard."
        }
    }
    public func spoken(_ value: Double) -> String { "\(Self.step(value)) of \(Self.steps). \(note(value))" }
}

/// The gate that keeps the speaker quiet until a signal is strong enough. The words of a call always stay in the log.
public enum Squelch {
    /// Below this the gate never closes, so the noise between calls is heard. GUESS: a real set opens somewhere in the first quarter of the turn.
    public static let openBelow = 0.15
    public static func isOpen(_ s: Double) -> Bool { s < openBelow }
    /// How far a signal must stand above the noise, in dB, to be heard. GUESS, set by ear.
    static func needed(_ s: Double) -> Double { isOpen(s) ? -.infinity : s * 22 - 3 }
}

extension RadioSound {
    /// What an open squelch lets through while nobody is talking. It ends as it begins, so it can go round and round.
    public static func openStatic(seconds: Double = 4, seed: UInt64 = 16) -> [Float] {
        var r = SeededRandom(seed: seed)
        let n = Int(seconds * sampleRate), blend = Int(0.1 * sampleRate), settle = Int(0.5 * sampleRate), all = settle + n + blend
        var out = [Float](repeating: 0, count: all)
        receive([Double](repeating: 0, count: all), [Bool](repeating: true, count: all), all, .init(pieces: [], lost: [], quality: 0, squelch: 0, isPhone: false, isOurs: false, seed: seed), &r, &out)
        var s = Array(out[settle..<(settle + n)])
        for i in 0..<blend { let k = Double(i) / Double(blend); s[i] = Float(Double(s[i]) * k.squareRoot() + Double(out[settle + n + i]) * (1 - k).squareRoot()) }
        return s
    }
}
