import Foundation

/// What a person floating in the lake can make out from there. The same odds decide what a caller says and what the
/// planner makes of it, so the chart never knows more than the call gave away.
public enum Landmarks {
    public enum Sight: Int, Codable, CaseIterable, Sendable { case bigSableFar, bigSableNear, breakwater, bluffs, beach, unsureLight, flash, onlyWater }

    static let eye = 1.0      // GUESS, a swimmer's eyes on the tops of the waves

    /// SOURCE: distance to the horizon in nautical miles is about 1.17 times the root of the height in feet.
    static func range(_ height: Double) -> Double { 1.17 * (eye.squareRoot() + height.squareRoot()) }

    /// The chance of each answer from one spot. They add up to 1.
    static func odds(_ p: Vec, _ w: Weather, _ t: Double) -> [Double] {
        let seas = w.seasFeet(t), dark = w.isDark(t), clear = w.visibilityNM
        // Waves hide the horizon most of the time.
        let lift = min(1, max(0.55, 1.1 - seas * 0.1))
        func seen(_ d: Double, _ limit: Double, _ soft: Double = 0.4) -> Double { 1 / (1 + exp(min(max((d - limit * lift) / soft, -30), 30))) }
        let sable = p.distance(to: Place.farLight) / Unit.nm, pier = p.distance(to: Place.harborEntrance) / Unit.nm
        let coast = Coast.now, chart = coast.chart, bigSable = coast.farLightFeet, breakwater = coast.breakwaterFeet, bluffs = coast.hillFeet, isStraight = coast.id == .ludington
        let shore = (isStraight ? max(0, chart.shoreX(p.y) - p.x) : chart.toLand(p)) / Unit.nm
        // The bluffs south of Ludington follow the shore. Elsewhere the high ground is one hill.
        let south = isStraight ? Vec(chart.shoreX(min(p.y, coast.hill.y)), min(p.y, coast.hill.y)) : coast.hill, high = p.distance(to: south) / Unit.nm
        var o = [Double](repeating: 0, count: Sight.allCases.count)
        if dark {
            // Only the lights show, and one flash looks like another.
            let a = seen(sable, min(range(bigSable), clear * 1.5)), b = seen(pier, min(range(breakwater), clear * 1.5))
            o[Sight.flash.rawValue] = 1 - (1 - a) * (1 - b)
            o[Sight.onlyWater.rawValue] = (1 - a) * (1 - b)
        } else {
            // GUESS: how far off each can be recognized by day, held to what the horizon and the haze allow.
            let a = seen(sable, min(range(bigSable), clear, 8)), b = seen(pier, min(range(breakwater), clear, 3.5)), near = seen(sable, 2.5)
            let hill = seen(high, min(range(bluffs), clear, 6)), sand = seen(shore, min(clear, 1.5), 0.2)
            let sure = 1 - Tuning.wrongLight
            o[Sight.bigSableNear.rawValue] = 1.2 * a * near
            o[Sight.bigSableFar.rawValue] = a * (1 - near) * sure + b * Tuning.wrongLight
            o[Sight.breakwater.rawValue] = b * sure + a * (1 - near) * Tuning.wrongLight
            o[Sight.bluffs.rawValue] = 0.7 * hill
            o[Sight.beach.rawValue] = sand
            o[Sight.unsureLight.rawValue] = 0.25 * (1 - (1 - a) * (1 - b))
            o[Sight.onlyWater.rawValue] = 2 * (1 - a) * (1 - b) * (1 - hill) * (1 - sand)
        }
        let total = o.reduce(0, +)
        guard total > 0 else { o[Sight.onlyWater.rawValue] = 1; return o }
        return o.map { $0 / total }
    }
    static func describe(_ p: Vec, _ w: Weather, _ t: Double, _ r: inout SeededRandom) -> Sight {
        var u = r.unit()
        for (i, o) in odds(p, w, t).enumerated() { u -= o; if u < 0 { return Sight(rawValue: i)! } }
        return .onlyWater
    }
}
