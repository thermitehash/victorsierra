import Foundation

/// Wind, waves, water and light for one case. The same record drives the truth and what the player reads from the buoy.
public struct Weather: Codable, Equatable, Sendable {
    public let month: Int, day: Int
    /// Hourly wind from midnight on the day of the case, for two days.
    let speedKnots: [Double], fromDegrees: [Double]
    public let waterC: Double
    public let visibilityNM: Double
    /// Running totals each minute, so drift over any period is two lookups. Rebuilt when loading.
    private var windRun: [Vec], breezeRun: [Vec]

    enum CodingKeys: String, CodingKey { case month, day, speedKnots, fromDegrees, waterC, visibilityNM }

    public init(month: Int, day: Int, speedKnots: [Double], fromDegrees: [Double], waterC: Double, visibilityNM: Double) {
        self.month = month; self.day = day; self.speedKnots = speedKnots; self.fromDegrees = fromDegrees
        self.waterC = waterC; self.visibilityNM = visibilityNM
        windRun = [.zero]; breezeRun = [.zero]
        for m in 0..<((speedKnots.count - 1) * 60) {
            let v = Self.wind(Double(m) * 60 + 30, speedKnots, fromDegrees), l = max(v.length, 0.01)
            windRun.append(windRun[m] + v * 60)
            breezeRun.append(breezeRun[m] + v * (60 / l))
        }
    }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        self.init(month: try c.decode(Int.self, forKey: .month), day: try c.decode(Int.self, forKey: .day),
                  speedKnots: try c.decode([Double].self, forKey: .speedKnots), fromDegrees: try c.decode([Double].self, forKey: .fromDegrees),
                  waterC: try c.decode(Double.self, forKey: .waterC), visibilityNM: try c.decode(Double.self, forKey: .visibilityNM))
    }

    private static func wind(_ t: Double, _ s: [Double], _ f: [Double]) -> Vec {
        let h = min(max(t / 3600, 0), Double(s.count) - 1.001), i = Int(h), k = h - Double(i)
        let a = Vec.polar(f[i] + 180, s[i] * Unit.knot), b = Vec.polar(f[i + 1] + 180, s[i + 1] * Unit.knot)
        return a * (1 - k) + b * k
    }
    /// Wind as a velocity: the way the air is moving, m/s.
    public func wind(_ t: Double) -> Vec { Self.wind(t, speedKnots, fromDegrees) }
    public func windKnots(_ t: Double) -> Double { wind(t).length / Unit.knot }
    public func windFrom(_ t: Double) -> Double { let w = wind(t); return normalizedDegrees(Vec.zero.bearing(to: w) + 180) }

    /// Total air movement between two times (metres), and the same with every wind counted as 1 m/s.
    func run(_ a: Double, _ b: Double) -> (wind: Vec, breeze: Vec) {
        func at(_ r: [Vec], _ t: Double) -> Vec {
            let m = min(max(t / 60, 0), Double(r.count) - 1.001), i = Int(m), k = m - Double(i)
            return r[i] * (1 - k) + r[i + 1] * k
        }
        return (at(windRun, b) - at(windRun, a), at(breezeRun, b) - at(breezeRun, a))
    }

    /// Open water upwind of Ludington, metres, by wind direction. Measured roughly on a map of Lake Michigan (GUESS).
    static func fetch(from d: Double) -> Double {
        let table: [Double] = [110, 40, 9, 8, 9, 60, 170, 200, 110, 100, 130, 150].map { $0 * 1000 }   // N, NNE, ENE, E...
        let k = normalizedDegrees(d) / 30, i = Int(k), f = k - Double(i)
        return table[i % 12] * (1 - f) + table[(i + 1) % 12] * f
    }
    /// Wave height in feet. SOURCE: fetch-limited deep-water growth formula (Shore Protection Manual), on the last three hours of wind.
    public func seasFeet(_ t: Double) -> Double {
        let r = run(t - 3 * 3600, t).wind * (1 / (3 * 3600.0)), u = max(r.length, 0.5), g = 9.81
        let h = 0.283 * tanh(0.0125 * pow(g * Self.fetch(from: normalizedDegrees(Vec.zero.bearing(to: r) + 180)) / (u * u), 0.42)) * u * u / g
        return max(0.3, h / Unit.foot)
    }
    public var waterF: Double { waterC * 9 / 5 + 32 }

    /// Sunrise and sunset in seconds after midnight, local time. SOURCE: NOAA solar equations.
    public var daylight: ClosedRange<Double> {
        let days = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334][month - 1] + day
        let g = 2 * Double.pi / 365 * (Double(days) - 0.5)
        let eq = 229.18 * (0.000075 + 0.001868 * cos(g) - 0.032077 * sin(g) - 0.014615 * cos(2 * g) - 0.040849 * sin(2 * g))
        let dec = 0.006918 - 0.399912 * cos(g) + 0.070257 * sin(g) - 0.006758 * cos(2 * g) + 0.000907 * sin(2 * g) - 0.002697 * cos(3 * g) + 0.00148 * sin(3 * g)
        let lat = 43.95 * Double.pi / 180
        let ha = acos(cos(90.833 * .pi / 180) / (cos(lat) * cos(dec)) - tan(lat) * tan(dec)) * 180 / .pi
        // Minutes, UTC-4 in summer and UTC-5 from November to March, near enough to the days the clocks change.
        let noon = 720 + 4 * 86.47 - eq - (month < 4 || month > 10 ? 300 : 240)
        return ((noon - 4 * ha) * 60)...((noon + 4 * ha) * 60)
    }
    public func isDark(_ t: Double) -> Bool {
        let d = t.truncatingRemainder(dividingBy: 86400)
        return d < daylight.lowerBound - 1500 || d > daylight.upperBound + 1500
    }

    /// Weather in kayak season. `calm` keeps the first case gentle.
    static func generate(_ r: inout SeededRandom, calm: Bool) -> Weather {
        let month = calm ? 9 : r.pick([5, 6, 6, 7, 7, 8, 8, 9, 9, 10])
        let c = Tuning.climate[month - 1]
        let water = min(max(r.gaussian(c.mean, c.sd), c.low), c.high)
        var speed = calm ? 9 : min(max(r.gaussian(c.windKnots + 1, 4), 3), 21)
        var from = calm ? 205 : r.uniform(0, 360)
        let build = calm ? 0.15 : r.gaussian(0.1, 0.5), veer = r.gaussian(0, calm ? 2 : 5)
        var s: [Double] = [], f: [Double] = []
        for _ in 0...48 {
            s.append(speed); f.append(normalizedDegrees(from))
            speed = min(max(speed + build + r.gaussian(0, calm ? 0.5 : 1.0), 2), 27); from += veer + r.gaussian(0, calm ? 4 : 8)
        }
        return Weather(month: month, day: Int(r.uniform(1, 28.99)), speedKnots: s, fromDegrees: f, waterC: water,
                       visibilityNM: calm ? 8 : r.pick([10, 8, 8, 6, 4]))
    }
}
