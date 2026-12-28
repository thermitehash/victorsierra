import Foundation

/// Turns clean recordings into something heard over a marine radio or a telephone: narrow band, static, fades and dead spots.
/// Plain arithmetic on samples, so it is tested without a phone.
public enum RadioSound {
    public static let sampleRate = 24_000.0

    public struct Call: Sendable {
        /// One entry per piece of the line. Each holds that piece's recordings in order.
        public var pieces: [[[Float]]]
        /// Pieces that fading swallowed, by index.
        public var lost: Set<Int>
        /// 0 is gone, 1 is clear.
        public var quality: Double
        /// 0 opens the speaker to every hiss, 1 shuts out all but strong signals.
        public var squelch: Double
        public var isPhone: Bool, isOurs: Bool
        public var seed: UInt64
        public init(pieces: [[[Float]]], lost: Set<Int>, quality: Double, squelch: Double, isPhone: Bool, isOurs: Bool, seed: UInt64) {
            self.pieces = pieces; self.lost = lost; self.quality = quality; self.squelch = squelch; self.isPhone = isPhone; self.isOurs = isOurs; self.seed = seed
        }
    }

    /// Second-order filter (Audio EQ Cookbook, Robert Bristow-Johnson).
    struct Biquad {
        var b0, b1, b2, a1, a2: Double, x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0
        init(highPass: Bool, _ hz: Double, q: Double = 0.707) {
            let w = 2 * Double.pi * hz / RadioSound.sampleRate, c = cos(w), al = sin(w) / (2 * q), a0 = 1 + al
            let k = highPass ? (1 + c) / 2 : (1 - c) / 2
            b0 = k / a0; b1 = (highPass ? -2 : 2) * k / a0; b2 = k / a0; a1 = -2 * c / a0; a2 = (1 - al) / a0
        }
        mutating func run(_ x: Double) -> Double {
            let y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2; x2 = x1; x1 = x; y2 = y1; y1 = y; return y
        }
    }

    public static func render(_ call: Call) -> [Float] {
        var r = SeededRandom(seed: call.seed)
        let rate = sampleRate, gap = Int(0.035 * rate), clean = call.isPhone || call.isOurs
        // Lay the pieces end to end, noting which stretches are lost.
        var voice: [Float] = [], gone: [Bool] = []
        func hush(_ n: Int, _ lost: Bool) { voice += [Float](repeating: 0, count: n); gone += [Bool](repeating: lost, count: n) }
        hush(Int((clean ? 0.10 : 0.22) * rate), false)
        for (i, piece) in call.pieces.enumerated() {
            let lost = !clean && call.lost.contains(i)
            for clip in piece { voice += clip; gone += [Bool](repeating: lost, count: clip.count); hush(gap, lost) }
        }
        let tail = clean ? 0 : Int(0.16 * rate), body = voice.count + Int(0.08 * rate)
        hush(Int(0.08 * rate) + tail, false)

        var hp = [Biquad(highPass: true, call.isPhone ? 280 : 300), Biquad(highPass: true, call.isPhone ? 280 : 300)]
        var lp = [Biquad(highPass: false, call.isPhone ? 3400 : 2900), Biquad(highPass: false, call.isPhone ? 3400 : 2900)]
        var np = [Biquad(highPass: true, 420), Biquad(highPass: false, 3600)]
        let weak = clean ? 0 : 1 - min(max(call.quality, 0), 1)
        let p = (r.uniform(0, 6), r.uniform(0, 6), r.uniform(0, 6)), f = (r.uniform(0.5, 0.9), r.uniform(1.4, 2.3), r.uniform(4, 7))
        var out = [Float](repeating: 0, count: voice.count), strength = 1.0, open = 1.0
        for i in voice.indices {
            let t = Double(i) / rate
            // Slow swells deepen as the signal weakens.
            let wave = (sin(t * f.0 * 6.283 + p.0) + 0.6 * sin(t * f.1 * 6.283 + p.1) + 0.25 * sin(t * f.2 * 6.283 + p.2)) / 1.85
            var aim = max(0, 1 - weak * 0.75 + wave * weak * 0.55)
            if gone[i] { aim *= 0.07 }
            if i >= body { aim = 0 }                       // they let go of the key
            strength += (aim - strength) * 0.004
            var x = Double(voice[i])
            for k in hp.indices { x = hp[k].run(x) }
            x = tanh(x * (call.isPhone ? 1.6 : 2.0)) * 0.7
            for k in lp.indices { x = lp[k].run(x) }
            var n = 0.0
            if !clean { n = np[1].run(np[0].run(r.uniform(-1, 1))) }
            // FM: static rises as the signal drops, and the voice fades later than the static arrives.
            let hiss = clean ? 0 : 0.012 + 0.30 * pow(1 - min(strength, 1), 1.6)
            let shut = !clean && i < body && strength < call.squelch * 0.55 && call.squelch > 0.02
            open += ((shut ? 0 : 1) - open) * 0.003
            let ending = i >= body ? max(0, 1 - call.squelch * 0.8) : 1        // the burst of static as the squelch closes
            out[i] = Float(min(max((x * min(1, strength * 1.35) + n * hiss * ending) * open, -0.98), 0.98))
        }
        // Soft edges, so nothing clicks but the key.
        let e = min(120, out.count / 2)
        for i in 0..<e { let k = Float(i) / Float(e); out[i] *= k; out[out.count - 1 - i] *= k }
        if !call.isPhone { for i in 0..<min(70, out.count) { out[i] += Float(sin(Double(i) * 0.55) * 0.22 * exp(-Double(i) / 18)) } }
        return out
    }
}
