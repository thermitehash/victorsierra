import Foundation

/// The latest marine forecast that was out at this point in the case, for any kind of case, and what the wind and waves have been
/// doing. A forecast is written hours ahead and is off by a realistic amount: it is never the weather the case really has in store.
///
/// SOURCE for the form: National Weather Service Instruction 10-3012 (periods, eight compass points, winds to the nearest 5 knots,
/// waves as a small range in feet, "becoming", "increasing", "diminishing", "building", "subsiding", "higher in and near
/// thunderstorms", waves left out where ice covers most of the water), and the nearshore forecasts of its Grand Rapids and Marquette offices.
/// SOURCE for the hours: the same, 4, 10, 16 and 22 UTC at the latest, which is 5 and 11 in the morning and evening in Michigan's winter
/// and, an hour earlier in UTC, in its summer too.
public struct Forecast: Equatable, Sendable {
    public struct Period: Equatable, Sendable { public let name: String, text: String }
    /// Seconds after midnight on the day of the case. Before zero when it came out the evening before.
    public let issued: Double
    /// "1041 Tue Jul 14"
    public let stamp: String
    public let zone: String
    /// "Small craft advisory", when the forecast itself calls for it.
    public let headline: String?
    public let periods: [Period]
}

/// What the station can read for itself right now.
public struct Conditions: Equatable, Sendable {
    public let wind: String, windTrend: String, waves: String, wavesTrend: String, water: String, visibility: String, light: String
}

extension Game {
    static let points = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"], pointNames = ["North", "Northeast", "East", "Southeast", "South", "Southwest", "West", "Northwest"]
    static func point(_ d: Double) -> Int { Int((normalizedDegrees(d) / 45).rounded()) % 8 }

    public var conditions: Conditions {
        let w = state.weather, t = clock, before = max(t - 3600, 0), day = (t / 86400).rounded(.down) * 86400, sun = w.daylight
        func trend(_ a: Double, _ b: Double, _ step: Double, _ up: String, _ down: String) -> String { b - a >= step ? up : a - b >= step ? down : "steady" }
        let up = t - day < sun.lowerBound ? "Sunrise \(Clock.text(sun.lowerBound))" : t - day < sun.upperBound ? "Sunset \(Clock.text(sun.upperBound))" : "Sunrise \(Clock.text(sun.lowerBound)) tomorrow"
        return Conditions(wind: "\(Self.points[Self.point(w.windFrom(t))]) \(Int(w.windKnots(t).rounded())) kt", windTrend: trend(w.windKnots(before), w.windKnots(t), 2, "rising", "easing"),
                          waves: "\(max(1, Int(w.seasFeet(t).rounded()))) ft", wavesTrend: trend(w.seasFeet(before), w.seasFeet(t), 0.5, "building", "subsiding"),
                          water: "\(Int(w.waterF.rounded()))°F", visibility: w.visibilityNM < 1 ? "\(Int((w.visibilityNM * Unit.nm / 0.9144 / 50).rounded()) * 50) yd" : "\(Int(w.visibilityNM.rounded())) nm", light: up)
    }

    /// When Sector said the storm would come, once it has been asked. "1630"
    public var stormWord: String? {
        guard let s = state.story, s.told != nil, s.stormAt > 0 else { return nil }
        return clock < s.stormAt ? "Sector's radar: storm off \(state.coast == .marquette ? "Marquette" : state.coast == .littlecreek ? "Little Creek" : "Ludington") at about \(Clock.text((s.stormAt / 900).rounded() * 900))." : "Sector's radar: the storm is here."
    }

    public var forecast: Forecast {
        let w = state.weather, storm = state.kind == .disabled ? state.story.map(\.stormAt) : nil
        // Its own dice, thrown from the date and the hour it came out. The case's are never touched, so looking changes nothing.
        func dice(_ slot: Int) -> SeededRandom { var r = SeededRandom(seed: state.seed &* 31 &+ UInt64(w.month * 100 + w.day) &* 7919 &+ UInt64(bitPattern: Int64(slot))); _ = r.next(); return r }
        // GUESS: it goes out between 5 and 40 minutes before its deadline.
        func out(_ slot: Int) -> Double { var r = dice(slot); return Double(5 + slot * 6) * 3600 - (r.uniform(5, 40).rounded()) * 60 }
        var slot = Int(((clock - 5 * 3600) / 21600).rounded(.down)) + 1; while out(slot) > clock { slot -= 1 }
        let issued = out(slot), due = 5 + slot * 6; var r = dice(slot); _ = r.unit()

        // GUESS: about 3 knots and 15 degrees off in the first period, and more in each one after it.
        var strong = 0.0, high = 0.0, stormy = false
        func text(_ n: Int, _ from: Double, _ to: Double) -> String {
            let off = r.gaussian(0, 3 * (1 + 0.35 * Double(n))), turned = r.gaussian(0, 15 * (1 + 0.35 * Double(n)))
            /// Before a line of storms arrives its wind isn't in the forecast, which gives no time for it either.
            func real(_ h: Double) -> Double { let t = min(max(h * 3600, 0), 47.9 * 3600); if let storm, issued < storm { return min(t, storm - 90 * 60) }; return t }
            func at(_ h: Double) -> (speed: Double, from: Double, feet: Double) {
                let t = real(h), v = max(w.windKnots(t) + off, 2), k = v / max(w.windKnots(t), 2)
                return (v, normalizedDegrees(w.windFrom(t) + turned), w.seasFeet(t) * min(max(k, 0.5), 1.8))
            }
            let a = at(from + (to - from) * 0.2), b = at(from + (to - from) * 0.8)
            strong = max(strong, a.speed, b.speed); high = max(high, a.feet, b.feet)
            func low(_ v: Double) -> Int { Int(((v - 2.5) / 5).rounded()) * 5 }
            func knots(_ v: Double) -> String { low(v) < 5 ? "less than 10 knots" : "\(low(v)) to \(low(v) + 5) knots" }
            let turns = Self.point(a.from) != Self.point(b.from) && abs(angleDifference(a.from, b.from)) > 30, grows = low(b.speed) - low(a.speed)
            var s = "\(Self.pointNames[Self.point(a.from)]) winds \(knots(a.speed))"
            if turns { s += " becoming \(Self.pointNames[Self.point(b.from)].lowercased())" + (grows == 0 || knots(a.speed) == knots(b.speed) ? "" : " \(knots(b.speed))") }
            else if grows != 0, knots(a.speed) != knots(b.speed) { s += (grows > 0 ? " increasing to " : " diminishing to ") + knots(b.speed) }
            s += "."
            let likely = storm.map { $0 > issued && $0 / 3600 > from - 2 && $0 / 3600 < to + 2 } ?? false
            if likely { stormy = true; s += " Thunderstorms likely. Some storms may be strong." }
            // The rain and the fog that the radar, the clouds and the airports show. GUESS: only the first period names them.
            if n == 0, !likely { switch sky.scene { case .showers: s += " Chance of showers."; case .lowCloud: s += " Rain likely."; case .fog: s += " Areas of dense fog."; default: break } }
            if state.kind == .ice { return s + " Waves omitted because of ice cover." }
            func feet(_ h: Double) -> (Int, String) { h < 1.25 ? (0, "1 foot or less") : h < 2.5 ? (1, "1 to 2 feet") : (Int(h.rounded(.down)), "\(Int(h.rounded(.down))) to \(Int(h.rounded(.down)) + 2) feet") }
            let f = feet(a.feet), g = feet(b.feet)
            s += " Waves \(f.1)" + (g.0 == f.0 ? "" : (g.0 > f.0 ? " building to " : " subsiding to ") + g.1) + "."
            return s + (likely ? " Winds and waves higher in and near thunderstorms." : "")
        }
        // Periods end at 6 in the morning and 6 in the evening.
        let hour = ((due % 24) + 24) % 24, midnight = due - hour, start = Double(hour == 5 || hour == 17 ? due + 1 : due)
        var periods: [Forecast.Period] = [], from = start, n = 0
        while periods.count < 3 {
            let to = Double(midnight + [18, 30, 42, 54].first { Double(midnight + $0) > from }!), night = Int(to) % 24 == 6 || Int(to) % 24 == -18
            let day = night ? Int((to / 24).rounded(.down)) - 1 : Int((to / 24).rounded(.down)), same = day * 24 == midnight
            let name = same ? (night ? (hour == 23 ? "Rest of tonight" : "Tonight") : hour == 11 ? "This afternoon" : "Today") : Self.weekday(w, day) + (night ? " night" : "")
            periods.append(.init(name: name, text: text(n, from, to))); from = to; n += 1
        }
        // SOURCE: weather.gov/marine/cwd. Great Lakes small craft advisory: 22 to 33 knots, or waves over 4 feet. Gale warning: 34 to 47 knots.
        let ice = state.kind == .ice
        let headline = strong >= 34 ? "Gale warning" : strong >= 22 || (high > 4 && !ice) ? "Small craft advisory" : stormy ? "Small craft should watch for thunderstorms" : nil
        let when = Int((issued / 86400).rounded(.down)), d = Self.date(w, when)
        return Forecast(issued: issued, stamp: "\(Clock.text(issued - Double(when) * 86400)) \(Self.weekday(w, when).prefix(3)) \(WeeklyEvent.months[d.month - 1].prefix(3)) \(d.day)",
                        zone: state.coast == .marquette ? "Marquette to Munising" : state.coast == .littlecreek ? "Mouth of Chesapeake Bay" : "Pentwater to Manistee", headline: headline, periods: periods)
    }

    /// Cases have a month and a day but no year. The days of the week are those of 2026.
    static func date(_ w: Weather, _ later: Int) -> (month: Int, day: Int, number: Int) {
        let lengths = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
        let n = ((lengths.prefix(w.month - 1).reduce(0, +) + w.day - 1 + later) % 365 + 365) % 365
        var m = 0, d = n; while d >= lengths[m] { d -= lengths[m]; m += 1 }
        return (m + 1, d + 1, n)
    }
    private static func weekday(_ w: Weather, _ later: Int) -> String {
        // January 1, 2026 was a Thursday.
        ["Thursday", "Friday", "Saturday", "Sunday", "Monday", "Tuesday", "Wednesday"][date(w, later).number % 7]
    }
}
