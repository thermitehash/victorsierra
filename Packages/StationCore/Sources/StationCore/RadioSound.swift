import Foundation

/// Turns clean recordings into something heard over a marine radio or a telephone: narrow band, static, fades and dead spots.
/// Plain arithmetic on samples, so it is tested without a phone.
public enum RadioSound {
    public static let sampleRate = 24_000.0
    /// Seconds of quiet between recordings, and before the first one.
    static let gap = 0.035
    static func lead(isInRoom: Bool, isClean: Bool) -> Double { isInRoom || isClean ? 0.10 : 0.22 }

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
        /// Someone in the room, not on the air.
        public var isInRoom = false
        public var seed: UInt64
        public init(pieces: [[[Float]]], lost: Set<Int>, quality: Double, squelch: Double, isPhone: Bool, isOurs: Bool, isInRoom: Bool = false, seed: UInt64) {
            self.isInRoom = isInRoom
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
        init(peak hz: Double, gain: Double, q: Double = 1.1) {
            let g = pow(10, gain / 40), w = 2 * Double.pi * hz / RadioSound.sampleRate, c = cos(w), al = sin(w) / (2 * q), a0 = 1 + al / g
            b0 = (1 + al * g) / a0; b1 = -2 * c / a0; b2 = (1 - al * g) / a0; a1 = b1; a2 = (1 - al / g) / a0
        }
        mutating func run(_ x: Double) -> Double {
            let y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2; x2 = x1; x1 = x; y2 = y1; y1 = y; return y
        }
    }

    private static let loudness = 0.72

    /// How far the signal stands above the noise, in dB, at each signal quality. GUESS, set by ear to keep static for weak calls.
    static func margin(_ quality: Double) -> Double {
        let q = min(max(quality, 0), 1)
        return q > 0.6 ? 25 + (q - 0.6) * 17.5 : q > 0.42 ? 14 + (q - 0.42) * 61 : 14 - (0.42 - q) * 30
    }

    /// An FM receiver, worked out sample by sample. The noise joins the radio signal, not the sound, so a good signal is
    /// quiet and a failing one crackles, then breaks into static.
    static func receive(_ sent: [Double], _ gone: [Bool], _ body: Int, _ call: Call, _ r: inout SeededRandom, _ out: inout [Float]) {
        let rate = sampleRate, swing = 2 * Double.pi * 3000 / rate, best = margin(call.quality), depth = 5 - 3 * min(max(call.quality, 0), 1)
        let p = (r.uniform(0, 6), r.uniform(0, 6)), f = (r.uniform(0.35, 0.7), r.uniform(1.1, 1.7))
        // Noise is held to the width of the channel.
        var width = (Biquad(highPass: false, 7000), Biquad(highPass: false, 7000)), noiseHP = Biquad(highPass: true, 300), noiseLP = Biquad(highPass: false, 3000)
        var angle = 0.0, last = (1.0, 0.0), soft = 0.0, level = best, open = 1.0, dB = best, isShut = false
        let needed = Squelch.needed(call.squelch)
        for i in sent.indices {
            let t = Double(i) / rate
            var aim = best + depth * (sin(t * f.0 * 6.283 + p.0) + 0.6 * sin(t * f.1 * 6.283 + p.1)) / 1.6
            if gone[i] { aim = min(aim - 14, -8) }        // these words are lost in the transcript too
            if i >= body { aim = -20 }                       // they let go of the key
            dB += (aim - dB) * 0.004; level += (dB - level) * 0.002
            angle += swing * sent[i]
            if angle > .pi { angle -= 2 * .pi } else if angle < -.pi { angle += 2 * .pi }
            let a = pow(10, dB / 20)
            let now = (a * cos(angle) + width.0.run(r.gaussian(0, 0.9)), a * sin(angle) + width.1.run(r.gaussian(0, 0.9)))
            // How fast the phase turns is the sound.
            let turn = atan2(now.1 * last.0 - now.0 * last.1, now.0 * last.0 + now.1 * last.1) / swing
            last = now
            soft += (turn - soft) * 0.55                       // takes the edge off the hiss
            let x = noiseLP.run(noiseHP.run(soft))
            // With no signal the raw noise is far louder than speech, so the set turns it down.
            let tame = level > 8 ? 1 : max(0.22, 0.22 + 0.78 * (level + 2) / 10)
            if i < body { isShut = level < needed }            // a call that never opened the squelch has no ending either
            open += ((isShut ? 0 : 1) - open) * 0.003
            let ending = i >= body ? max(0, 1 - call.squelch * 0.8) : 1        // the brief static as the squelch closes
            out[i] = Float(min(max(x * loudness * tame * open * ending, -0.98), 0.98))
        }
    }

    public static func render(_ call: Call) -> [Float] {
        if call.isInRoom { return [Float](repeating: 0, count: 2400) + call.pieces.joined().joined() + [Float](repeating: 0, count: 2400) }
        var r = SeededRandom(seed: call.seed)
        let rate = sampleRate, gap = Int(Self.gap * rate), clean = call.isPhone || call.isOurs
        // Lay the pieces end to end, noting which stretches are lost.
        var voice: [Float] = [], gone: [Bool] = []
        func hush(_ n: Int, _ lost: Bool) { voice += [Float](repeating: 0, count: n); gone += [Bool](repeating: lost, count: n) }
        hush(Int(lead(isInRoom: false, isClean: clean) * rate), false)
        for (i, piece) in call.pieces.enumerated() {
            let lost = !call.isOurs && call.lost.contains(i)
            for clip in piece { voice += clip; gone += [Bool](repeating: lost, count: clip.count); hush(gap, lost) }
        }
        let tail = clean ? 0 : Int(0.09 * rate), body = voice.count + Int(0.08 * rate)
        hush(Int(0.08 * rate) + tail, false)

        var hp = [Biquad(highPass: true, call.isPhone ? 280 : 300), Biquad(highPass: true, call.isPhone ? 280 : 300)]
        var lp = [Biquad(highPass: false, call.isPhone ? 3400 : 3000), Biquad(highPass: false, call.isPhone ? 3400 : 3000)]
        var out = [Float](repeating: 0, count: voice.count)
        if call.isPhone {
            // A cell call loses short stretches cleanly, with no hiss. Words lost in the transcript go completely.
            var hold = 0, on = true, level = 1.0
            let trouble = max(0, 0.8 - call.quality)
            for i in voice.indices {
                if hold == 0 { on = !(on && r.chance(trouble * 0.45)); hold = Int((on ? r.uniform(0.25, 0.9) : r.uniform(0.03, 0.05 + trouble * 0.15)) * rate) }
                hold -= 1; level += ((on && !gone[i] ? 1 : 0) - level) * 0.02
                var x = Double(voice[i]) * level
                for k in hp.indices { x = hp[k].run(x) }
                x = tanh(x * 1.6) * 0.7
                for k in lp.indices { x = lp[k].run(x) }
                out[i] = Float(x)
            }
        } else {
            // The sender's microphone and limiter: narrow, forward and evenly loud.
            var bright = Biquad(peak: 1900, gain: 5), power = 0.0, sent = [Double](repeating: 0, count: voice.count)
            for i in voice.indices {
                var x = Double(voice[i])
                for k in hp.indices { x = hp[k].run(x) }
                x = bright.run(x); power += (x * x - power) * 0.0012
                x = min(max(x / max(power.squareRoot(), 0.07) * 0.32, -0.75), 0.75)
                for k in lp.indices { x = lp[k].run(x) }
                sent[i] = x
            }
            if clean { for i in out.indices { out[i] = Float(sent[i] * loudness) } } else { receive(sent, gone, body, call, &r, &out) }
        }
        // Soft edges, so nothing clicks but the key.
        let e = min(120, out.count / 2)
        for i in 0..<e { let k = Float(i) / Float(e); out[i] *= k; out[out.count - 1 - i] *= k }
        if !call.isPhone { for i in 0..<min(70, out.count) { out[i] += Float(sin(Double(i) * 0.55) * 0.22 * exp(-Double(i) / 18)) } }
        return out
    }
}
