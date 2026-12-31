import Foundation

/// The sound of older radio: Morse from spark sets and tube sets, and voices on the AM marine band (2182 kHz and its neighbors).
/// The set turns itself up when a signal fades, so the static rises as the voice sinks. Everything here is worked out from
/// numbers. No recording is used.
///
/// The squelch knob works on these too, as Heather asked. Whether sets of the time had one is not confirmed, and early Morse
/// receivers are treated as if they did. That is a simplification for the game.
public enum OldRadio {
    public enum Sender: Equatable, Sendable {
        /// A spark set, heard as a rough buzz at this many sparks a second. Early sets ran from about 50 to 1,000.
        case spark(Double)
        /// A tube set that sends a steady musical tone. Ships used this kind for distress, because any receiver could hear it.
        case tone(Double)
    }

    /// Morse as heard in the operator's headphones. `quality` is 0 for gone and 1 for clear.
    public static func render(_ strokes: [Morse.Stroke], from sender: Sender, quality: Double, squelch: Double, seed: UInt64) -> [Float] {
        let rate = RadioSound.sampleRate, lead = Int(0.4 * rate)
        // Work from the running total, so rounding never drifts away from the transcript.
        var down = [Bool](repeating: false, count: lead), total = 0.0
        for s in strokes { total += s.seconds; down += [Bool](repeating: s.isDown, count: max(0, lead + Int(total * rate) - down.count)) }
        down += [Bool](repeating: false, count: lead)
        var r = SeededRandom(seed: seed), signal = [Double](repeating: 0, count: down.count), key = 0.0, phase = 0.0, ring = 1.0
        // An old headphone rings at about 1,000 Hz. GUESS, set by ear.
        var phone = RadioSound.Biquad(peak: 1000, gain: 7, q: 1.4)
        for i in down.indices {
            key += ((down[i] ? 1 : 0) - key) * 0.012        // about 3 thousandths of a second, so the key doesn't click
            switch sender {
            case .tone(let hz):
                phase += hz / rate; signal[i] = key * (sin(2 * .pi * phase) + 0.18 * sin(4 * .pi * phase))
            case .spark(let sparks):
                phase += sparks / rate
                if phase >= 1 { phase -= 1 + r.gaussian(0, 0.05); ring = r.uniform(0.7, 1) }        // no two sparks are alike
                let since = max(0, phase) / sparks
                signal[i] = key * phone.run(ring * exp(-since * 900) - 0.35) * 3        // as loud as a tube set
            }
        }
        // The gate holds through the gaps inside a word and closes between words, once the key has been up for a while.
        var up = Int.max / 2; let hold = Int(hang * rate)
        let isOn = down.map { d -> Bool in up = d ? 0 : up + 1; return up < hold }
        return receive(signal, isOn, quality: quality, squelch: squelch, r: &r)
    }
    /// Seconds the squelch stays open after the key goes up. GUESS: about the gap between two letters at 14 words
    /// a minute. It opens again at once, so a slower hand loses nothing.
    static let hang = 0.25

    /// A voice on the AM marine band. `clips` are clean recordings, end to end.
    public static func render(voice clips: [[Float]], quality: Double, squelch: Double, seed: UInt64) -> [Float] {
        let rate = RadioSound.sampleRate, edge = [Float](repeating: 0, count: Int(0.35 * rate))
        let voice = edge + Array(clips.joined()) + edge
        var hp = [RadioSound.Biquad(highPass: true, 320), .init(highPass: true, 320)], lp = [RadioSound.Biquad(highPass: false, 2600), .init(highPass: false, 2600)]
        var carbon = RadioSound.Biquad(peak: 1500, gain: 6), power = 0.0, r = SeededRandom(seed: seed)
        let signal = voice.map { v -> Double in
            // A carbon microphone: narrow, forward and a little rough on loud words.
            var x = Double(v); for k in hp.indices { x = hp[k].run(x) }
            x = carbon.run(x); power += (x * x - power) * 0.0012
            x = x / max(power.squareRoot(), 0.07) * 0.42; x = tanh(x * 1.5 + 0.12) - tanh(0.12)
            for k in lp.indices { x = lp[k].run(x) }
            return x
        }
        // A voice's carrier is on for the whole call, pauses and all.
        let isOn = voice.indices.map { $0 >= edge.count / 2 && $0 < voice.count - edge.count / 2 }
        return receive(signal, isOn, quality: quality, squelch: squelch, r: &r)
    }

    /// How loud the noise is beside the signal. GUESS, set by ear.
    static func noise(_ quality: Double) -> Double { 0.012 + 0.55 * pow(1 - min(max(quality, 0), 1), 2.2) }

    /// An AM receiver: slow fades, steady noise, crackles of far-off lightning, and a set that turns itself up as the signal sinks.
    private static func receive(_ signal: [Double], _ isOn: [Bool], quality: Double, squelch: Double, r: inout SeededRandom) -> [Float] {
        let rate = RadioSound.sampleRate, q = min(max(quality, 0), 1), noise = noise(q), depth = 0.12 + 0.4 * (1 - q)
        let p = (r.uniform(0, 6), r.uniform(0, 6)), f = (r.uniform(0.10, 0.18), r.uniform(0.35, 0.6))
        var hp = RadioSound.Biquad(highPass: true, 300), lp = [RadioSound.Biquad(highPass: false, 2800), .init(highPass: false, 2800)]
        var gain = 1.0, crackle = 0.0
        // The same strengths and the same knob as the voice radio, so one setting means the same thing on both.
        let best = RadioSound.margin(q), needed = Squelch.needed(squelch); var open = needed == -.infinity ? 1.0 : 0.0
        var out = [Float](repeating: 0, count: signal.count)
        for i in signal.indices {
            let t = Double(i) / rate
            let fade = 1 - depth * (0.5 + 0.3 * sin(t * f.0 * 6.283 + p.0) + 0.2 * sin(t * f.1 * 6.283 + p.1))
            if r.chance((0.4 + 5 * (1 - q)) / rate) { crackle = r.uniform(1, 4) }       // a stroke of lightning, far away
            crackle *= 0.9985
            let level = fade * (0.35 + 0.65 * q)
            gain += (1 / max(level, 0.15) - gain) * 0.0002
            var x = (signal[i] * level + r.gaussian(0, noise * (1 + crackle))) * gain * 0.5
            x = hp.run(x); for k in lp.indices { x = lp[k].run(x) }
            let dB = isOn[i] ? best + 20 * log10(fade / (1 - depth / 2)) : -20
            open += ((dB < needed ? 0 : 1) - open) * 0.02           // about 2 thousandths of a second, so no dot is clipped
            out[i] = Float(tanh(x) * open)
        }
        let e = min(1200, out.count / 2)
        for i in 0..<e { let k = Float(i) / Float(e); out[i] *= k; out[out.count - 1 - i] *= k }
        return out
    }
}
