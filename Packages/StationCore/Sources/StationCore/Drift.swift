import Foundation

/// What decides one object's drift: its leeway, plus the bit of current nobody can predict.
struct Drifter: Codable, Equatable, Sendable {
    var leeway: Leeway
    var downError: Double, crossSign: Double, crossError: Double
    /// Leftover current, shared by everything in the same water.
    var current: Vec
    /// Behind the breakwater, or holding on to it, so nothing moves it. Optional so older saves still open.
    var isStill: Bool?

    init(_ l: Leeway, current: Vec, _ r: inout SeededRandom) {
        leeway = l; self.current = current
        downError = r.gaussian(0, l.downSpread); crossSign = r.chance(0.5) ? 1 : -1; crossError = r.gaussian(0, l.crossSpread)
    }
    /// How far it goes between two times from `p`. On a coast with a tide the current depends on the place, so the way is followed step by step.
    /// `b` may come before `a`, which runs the drift backward.
    func displacement(_ w: Weather, _ a: Double, _ b: Double, from p: Vec, _ m: Tide.Moment? = nil) -> Vec {
        guard isStill != true, let tide = Coast.now.tide else { return own(w, a, b) }
        if let m { return own(w, a, b) + tide.current(p, m) * (b - a) }
        return tide.carry(p, w, a, b) { own(w, $0, $1) }
    }
    /// Where it was at `a`, if it is at `p` at `b`.
    func origin(of p: Vec, _ w: Weather, _ a: Double, _ b: Double) -> Vec { Coast.now.tide == nil ? p - own(w, a, b) : p + displacement(w, b, a, from: p) }
    /// Everything but the tide.
    private func own(_ w: Weather, _ a: Double, _ b: Double) -> Vec {
        if isStill == true { return .zero }
        let (wind, breeze) = w.run(a, b)
        let down = wind * leeway.downSlope + breeze * (leeway.downOffset + downError)
        let cross = (wind * leeway.crossSlope + breeze * crossError).rotated(clockwise: 90) * crossSign
        return down + cross + Self.windCurrent(wind) + current * (b - a)
    }
    static func windCurrent(_ wind: Vec) -> Vec { wind.rotated(clockwise: Tuning.currentDegreesRight) * Tuning.currentShareOfWind }
    /// Average drift of a person: what a planner, or a datum marker buoy, would assume.
    static func expectedPersonDrift(_ w: Weather, _ a: Double, _ b: Double) -> Vec { expected(.person, w, a, b) }
    static func expectedDrift(_ target: Target, _ w: Weather, _ a: Double, _ b: Double, from p: Vec, extra: Vec = .zero) -> Vec {
        guard let tide = Coast.now.tide else { return expected(target, w, a, b) + extra * (b - a) }
        return tide.carry(p, w, a, b) { expected(target, w, $0, $1) + extra * ($1 - $0) }
    }
    /// Where something expected at `p` at `b` should be at `a`.
    static func expectedOrigin(_ target: Target, _ w: Weather, _ a: Double, _ b: Double, of p: Vec, extra: Vec = .zero) -> Vec {
        Coast.now.tide == nil ? p - (expected(target, w, a, b) + extra * (b - a)) : p + expectedDrift(target, w, b, a, from: p, extra: extra)
    }
    /// What goes only with the water: the wind's share, and the tide's.
    static func waterDrift(_ w: Weather, _ a: Double, _ b: Double, from p: Vec, extra: Vec = .zero) -> Vec {
        func wind(_ a: Double, _ b: Double) -> Vec { windCurrent(w.run(a, b).wind) }
        guard let tide = Coast.now.tide else { return wind(a, b) + extra * (b - a) }
        return tide.carry(p, w, a, b) { wind($0, $1) + extra * ($1 - $0) }
    }
    private static func expected(_ target: Target, _ w: Weather, _ a: Double, _ b: Double) -> Vec {
        let (wind, breeze) = w.run(a, b), l = target.leeway
        return wind * l.downSlope + breeze * l.downOffset + windCurrent(wind)
    }
}

public enum Clothing: String, Codable, Sendable { case street, wetsuit, drysuit }

enum Survival {
    /// Published range of hours to exhaustion and hours of survival at a water temperature.
    static func hours(waterC c: Double, _ clothing: Clothing) -> (exhaustion: ClosedRange<Double>, survival: ClosedRange<Double>) {
        let t = Tuning.survival
        let k = clothing == .street ? 1 : clothing == .wetsuit ? Tuning.wetsuitFactor : Tuning.drysuitFactor
        func scale(_ r: ClosedRange<Double>) -> ClosedRange<Double> { (r.lowerBound * k)...(r.upperBound * k) }
        guard c > t[0].c else { return (scale(t[0].exhaustion), scale(t[0].survival)) }
        guard let i = t.indices.dropLast().first(where: { c <= t[$0 + 1].c }) else { return (scale(t.last!.exhaustion), scale(t.last!.survival)) }
        let f = (c - t[i].c) / (t[i + 1].c - t[i].c)
        func mix(_ a: ClosedRange<Double>, _ b: ClosedRange<Double>) -> ClosedRange<Double> {
            exp(log(a.lowerBound) * (1 - f) + log(b.lowerBound) * f)...exp(log(a.upperBound) * (1 - f) + log(b.upperBound) * f)
        }
        return (scale(mix(t[i].exhaustion, t[i + 1].exhaustion)), scale(mix(t[i].survival, t[i + 1].survival)))
    }
    static func sample(_ r: ClosedRange<Double>, _ u: Double) -> Double { exp(log(r.lowerBound) + (log(r.upperBound) - log(r.lowerBound)) * u) }
}

enum Spotting {
    /// Width of water, in metres, a small boat effectively sweeps for one person.
    static func sweepWidth(_ w: Weather, _ t: Double, lifeJacket: Double, bright: Bool = true) -> Double {
        let wind = w.windKnots(t), seas = w.seasFeet(t)
        var s = Tuning.sweepPerson(visibilityNM: w.visibilityNM) * (1 + (Tuning.sweepLifeJacket - 1) * lifeJacket)
        if lifeJacket > 0, bright { s *= 1 + (Tuning.sweepBrightClothing - 1) * lifeJacket }
        // Published steps, joined smoothly so a one-knot change never jumps the result.
        func fade(_ x: Double, _ a: Double, _ b: Double) -> Double { min(max((x - a) / (b - a), 0), 1) }
        let m = max(fade(wind, 12, 17), fade(seas, 2, 3.5)), rough = max(fade(wind, 22, 27), fade(seas, 4.5, 5.5))
        s *= 1 - (1 - Tuning.sweepModerate) * m - (Tuning.sweepModerate - Tuning.sweepRough) * rough
        if w.isDark(t) { s *= Tuning.sweepNight }
        return s * min(1, w.visibilityNM / 3)
    }
    /// Sweep width divided by the standard deviation of the spotting curve.
    static let shape: Double = {
        var sum = 0.0
        for k in -600..<600 { let u = Double(k) / 100 + 0.005; sum += (1 - exp(-Tuning.detectionPeak * exp(-u * u / 2))) * 0.01 }
        return sum
    }()
    /// Spotting hazard for a boat that moved `run` metres at distance `d`. Passing at any range adds up to the spotting curve.
    @inline(__always) static func hazard(distanceSquared d2: Double, run: Double, sweep: Double) -> Double {
        let s = sweep / shape
        let x = d2 / (2 * s * s)
        return x > 12 ? 0 : Tuning.detectionPeak / (s * 2.5066282746) * exp(-x) * run
    }
}
