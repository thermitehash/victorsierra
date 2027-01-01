import Foundation

/// What a lighthouse shows, in its real rhythm.
public struct Lamp: Decodable, Sendable, Equatable {
    public enum Color: String, Decodable, Sendable { case white = "W", red = "R", green = "G", yellow = "Y", whiteAndRed = "WR" }
    /// How a chart names the rhythm: F is steady, Fl flashes, Oc is mostly lit, Iso is lit and dark in equal parts, and Q flashes about once a second, so its time isn't printed.
    /// SOURCE: U.S. Chart No. 1, section P.
    public let kind: String, color: Color
    /// The color of each time it is lit, for a light that takes turns.
    public let colors: [Color]?
    /// Seconds from one start to the next, and when it is lit within them, as start and length. A steady light has neither.
    public let period: Double?, lit: [[Double]]?

    /// A chart leaves out the W of a light that is only white. SOURCE: U.S. Chart No. 1, P 11.1.
    public var short: String { [kind, color == .white ? nil : color.rawValue, kind == "Q" || kind.hasPrefix("Mo(A)") ? nil : period.map { "\($0.formatted(.number.locale(Locale(identifier: "en_US"))))s" }].compactMap { $0 }.joined(separator: " ") }
    /// The color it shows now. One with a red sector is drawn white: which of the two is seen depends on where from.
    public func color(at t: Double?) -> Color {
        guard let t, let period, let lit, let colors else { return colors?.first ?? color }
        let q = Horn.phase(t, period); return lit.indices.last { lit[$0][0] <= q }.map { colors[$0] } ?? color
    }
    /// 0 is dark and 1 is lit. The lamp takes a moment to come on and go out.
    public func brightness(at t: Double) -> Double {
        guard let period, let lit else { return 1 }
        let q = Horn.phase(t, period), soft = 0.12
        return lit.map { s in min(max(min((q - s[0]) / soft, (s[0] + s[1] - q) / soft), 0), 1) }.max() ?? 0
    }
}

/// A lighthouse's fog horn. Most on the Great Lakes sound only when a mariner calls for them by radio, for 45 minutes. SOURCE: 33 CFR 62.47.
/// GUESS: that somebody always has in fog, so the player hears them whenever the visibility is low.
public struct Horn: Decodable, Sendable, Equatable {
    /// How many blasts, how long each is, and seconds from the start of one group to the next.
    public let blasts: Int, length: Double, every: Double
    /// GUESS, nautical miles of visibility under which the horns sound.
    public static let fog = 1.0
    /// Seconds from one blast to the next in a group. GUESS: silent for as long as it sounds.
    public var starts: [Double] { (0..<blasts).map { Double($0) * 2 * length } }

    static func phase(_ t: Double, _ period: Double) -> Double { let q = t.truncatingRemainder(dividingBy: period); return q < 0 ? q + period : q }
    /// Seconds since each blast of this group began, for those that have.
    public func ages(at t: Double) -> [Double] { let q = Self.phase(t, every); return starts.map { q - $0 }.filter { $0 >= 0 } }
    /// Whether a blast begins after `a` and no later than `b`.
    public func begins(after a: Double, by b: Double) -> Bool { b > a && starts.contains { s in ((b - s) / every).rounded(.down) > ((a - s) / every).rounded(.down) } }

    /// One blast, made from sine waves: a steady low note that swells in and rings on over the water, with two echoes.
    /// GUESS: the pitch of 300 Hz and the echoes. No recording was used.
    public static func sound(_ length: Double, rate: Double = RadioSound.sampleRate) -> [Float] {
        let n = Int((length + 1.6) * rate), step = 2 * Double.pi * 300 / rate
        var dry = [Double](repeating: 0, count: n)
        for i in 0..<n {
            let t = Double(i) / rate, angle = step * Double(i)
            var v = 0.0; for h in 1...5 { v += sin(angle * Double(h)) / pow(Double(h), 1.7) }
            let swell: Double = t < length ? min(t / 0.12, 1) : exp((length - t) * 3.4)
            dry[i] = v * swell
        }
        var wet = [Double](repeating: 0, count: n)
        for (late, share) in [(0.0, 0.30), (0.19, 0.10), (0.43, 0.05)] {
            let from = Int(late * rate); for i in from..<n { wet[i] += dry[i - from] * share }
        }
        let fade = 0.05 * rate
        return wet.enumerated().map { i, v in Float(v * min(1, Double(n - 1 - i) / fade)) }
    }
}
