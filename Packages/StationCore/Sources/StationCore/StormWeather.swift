import Foundation

/// The storm's wind, waves and light where the search was, hour by hour from 6 PM on November 10, 1975. Times are seconds after midnight that day, in Eastern time.
///
/// SOURCE for the first evening: the wind and waves rebuilt by Hultquist and others, "Reexamination of the 9-10 November 1975 Edmund Fitzgerald Storm Using Today's
/// Technology" (Bulletin of the American Meteorological Society, 2006), and the following ship's own report of 50 knots from 300 degrees at 7 PM, in the Marine Board report.
/// SOURCE from the morning of the 11th: the hourly readings at Sault Ste. Marie in NOAA's Integrated Surface Database. GUESS: a third more wind out on the lake.
/// GUESS: how fast the waves went down afterwards. Nobody measured them.
public enum StormWeather {
    static let firstHour = 18
    static let knots: [Double] = [50, 50, 50, 48, 46, 42, 39, 37, 34, 31, 28, 25, 22, 19, 5, 7, 7, 9, 10, 8, 7, 5, 5, 4, 4, 4, 7, 10, 8, 9, 14, 12, 12, 12, 16, 18, 16, 16, 13, 17, 14, 10, 17, 16, 9, 16, 14, 13, 12, 14, 18, 17, 18, 18, 17, 16, 14, 14, 12, 17, 13, 14, 17, 10, 17, 19, 18, 17, 16, 14, 13, 16, 12, 13, 13, 12, 13, 13, 12, 10]
    static let from: [Double] = [300, 300, 300, 300, 300, 300, 300, 300, 300, 300, 300, 300, 300, 300, 200, 220, 210, 230, 250, 290, 290, 140, 200, 200, 230, 160, 100, 70, 110, 90, 80, 100, 80, 100, 90, 90, 100, 80, 120, 100, 100, 100, 80, 80, 50, 60, 50, 50, 70, 50, 60, 40, 40, 40, 40, 30, 20, 40, 350, 10, 360, 20, 20, 10, 10, 10, 360, 360, 350, 340, 360, 10, 10, 10, 10, 20, 10, 360, 20, 360]
    /// Wave height in feet at some hours, joined by straight lines.
    static let waves: [(hour: Double, feet: Double)] = [(18, 21), (19, 23), (20, 25), (21, 24), (24, 21), (27, 17), (30, 13), (33, 9), (36, 7), (42, 4), (48, 3), (60, 4), (96, 4)]
    /// SOURCE: the study's water temperature, about 7 °C.
    public static let waterC = 7.0
    /// SOURCE: NOAA's solar equations at the Sault, November 11: sunrise 7:35 AM and sunset 5:03 PM. First light is half an hour before.
    static let firstLight = 7.1 * 3600, lastLight = 17.5 * 3600
    /// SOURCE: the Marine Board: low cloud delayed the aircraft on November 12. The readings at Wawa had it at 700 to 800 feet that morning. GUESS for the hour it lifted.
    static let grounded: ClosedRange<Double> = 176_400 ... 208_800        // 1 AM to 10 AM

    private static func air(_ h: Double) -> Vec {
        let k = min(max(h - Double(firstHour), 0), Double(knots.count) - 1.001), i = Int(k), f = k - Double(i)
        return Vec.polar(from[i] + 180, knots[i] * Unit.knot) * (1 - f) + Vec.polar(from[i + 1] + 180, knots[i + 1] * Unit.knot) * f
    }
    public static func wind(_ t: Double) -> (knots: Double, from: Double) { let v = air(t / 3600); return (v.length / Unit.knot, normalizedDegrees(Vec.zero.bearing(to: v) + 180)) }
    public static func seasFeet(_ t: Double) -> Double {
        let h = t / 3600; guard h > waves[0].hour else { return waves[0].feet }
        guard let i = waves.indices.dropLast().first(where: { h <= waves[$0 + 1].hour }) else { return waves.last!.feet }
        let a = waves[i], b = waves[i + 1]; return a.feet + (b.feet - a.feet) * (h - a.hour) / (b.hour - a.hour)
    }
    public static func isDark(_ t: Double) -> Bool { let d = t.truncatingRemainder(dividingBy: 86400); return d < firstLight || d > lastLight }
    /// The air's whole run, by the minute, so a drift between two times is two lookups.
    private static let sums: [Vec] = {
        var all = [Vec.zero]; for m in 0..<((knots.count - 1) * 60) { all.append(all[m] + air(Double(firstHour) + (Double(m) + 0.5) / 60) * 60) }; return all
    }()
    static func run(_ a: Double, _ b: Double) -> Vec {
        func at(_ t: Double) -> Vec { let m = min(max(t / 60 - Double(firstHour * 60), 0), Double(sums.count) - 1.001), i = Int(m), k = m - Double(i); return sums[i] * (1 - k) + sums[i + 1] * k }
        return at(b) - at(a)
    }
}
