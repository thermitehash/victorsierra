import Foundation

/// The wind at one place on a wind map, rounded to five knots as the marks on the chart are.
/// SOURCE: National Weather Service, "Wind Barb Info": a short barb is 5 knots, a long one 10 and a pennant 50, and the shaft points to where the wind comes from.
public struct WindBarb: Equatable, Sendable {
    public let knots: Int, from: Double
    public var pennants: Int { knots / 50 }
    public var full: Int { knots % 50 / 10 }
    public var half: Int { knots % 10 / 5 }
}

extension Sky {
    /// The moment in the case's own weather that a place is having now. The storm's wind comes with the storm, sooner or later than at the harbor.
    func when(_ p: Vec, _ t: Double) -> Double {
        guard case .line(let at) = scene else { return t }
        return t - (ahead(p, t, of: at) - ahead(harbor, t, of: at)) / max(steer.length, 1)
    }
}

/// The wind map is an hourly or oftener best estimate, put together from airports, buoys and a forecast model. It isn't a measurement.
/// SOURCE: NOAA, Real-Time Mesoscale Analysis, rapid update: every 15 minutes, out 15 minutes later, for squares of 2.5 km.
extension SkyView {
    public static let windEvery = 900.0
    static let windLate = 900.0, windSquare = 2500.0
    /// GUESS: how far off each part of the wind can be, in knots, and over how many metres it stays off the same way.
    static let windOff = 4.5, windPatch = 30_000.0

    /// When the newest wind map was made.
    public func windTime(at clock: Double) -> Double { ((clock - Self.windLate) / Self.windEvery).rounded(.down) * Self.windEvery }
    /// The last one made by some moment in the past, and never one that isn't out yet.
    public func windTime(by past: Double, at clock: Double) -> Double { min((past / Self.windEvery).rounded(.down) * Self.windEvery, windTime(at: clock)) }
    /// What the wind map made at this time says about a place.
    public func wind(at p: Vec, taken t: Double) -> WindBarb {
        let v = air(at: p, taken: t); return WindBarb(knots: Int((v.length / Unit.knot / 5).rounded()) * 5, from: normalizedDegrees(Vec.zero.bearing(to: v) + 180))
    }
    /// The same before it is rounded: the way the air moves, in metres a second.
    func air(at p: Vec, taken t: Double) -> Vec {
        let s = Self.windSquare, q = Vec((p.x / s).rounded() * s, (p.y / s).rounded() * s), n = q * (1 / Self.windPatch), turn = t / Self.windEvery * 0.37
        func off(_ k: Double) -> Double { (sky.noise(n + Vec(k + turn, k * 2.3)) * 2 - 1) * Self.windOff * Unit.knot }
        return sky.weather.wind(sky.when(q, t)) + Vec(off(211.5), off(503.1))
    }

    /// The sea map comes from a wave model that is run every hour. SOURCE: Geoscientific Model Development 17, 1023 (2024), the Great Lakes waves system.
    /// GUESS: it is out half an hour later, it is up to a fifth off, and the bay's map is as good.
    public var isIced: Bool { sky.isIced }
    public static let seasEvery = 3600.0
    static let seasLate = 1800.0, seasOff = 0.4
    public func seasTime(at clock: Double) -> Double { ((clock - Self.seasLate) / Self.seasEvery).rounded(.down) * Self.seasEvery }
    public func seasTime(by past: Double, at clock: Double) -> Double { min((past / Self.seasEvery).rounded(.down) * Self.seasEvery, seasTime(at: clock)) }
    /// How high the waves are at a place by that map, in whole feet, or nothing where ice covers the lake. Forecasts leave the waves out then too.
    /// The map is of open water, so it has nothing for the harbor behind its breakwaters either.
    public func seas(at p: Vec, taken t: Double) -> Int? {
        sky.isIced || Harbor.contains(p) ? nil : max(Int(feet(at: p, taken: t).rounded()), 1)
    }
    func feet(at p: Vec, taken t: Double) -> Double {
        let n = p * (1 / Self.windPatch), k = 1 + (sky.noise(n + Vec(811.3 + t / Self.seasEvery * 0.37, 97.7)) - 0.5) * Self.seasOff
        return sky.weather.seasFeet(sky.when(p, t)) * k
    }

    /// What moves the water on the chart, now or at a time on the slider.
    public func water(at clock: Double, back: Double? = nil) -> Water { Water(self, clock, back) }
}

/// The wind and the waves the chart's water is drawn with, place by place. They are those of the two maps, and near the harbor those the station
/// reads there now. So the water never shows weather that the station couldn't know about.
public struct Water: Sendable {
    /// GUESS: how far from the harbor its own readings still count in full, and where they stop counting, in metres.
    static let near = 10_000.0, far = 45_000.0
    /// A new map takes over little by little, in seconds of the case, so the water never jumps.
    static let ease = 300.0
    private let sky: SkyView, windAt: Double, windIn: Double, seasAt: Double, seasIn: Double, moreWind: Vec, moreFeet: Double

    init(_ s: SkyView, _ clock: Double, _ back: Double?) {
        sky = s
        if let back { windAt = s.windTime(by: back, at: clock); seasAt = s.seasTime(by: back, at: clock); windIn = 1; seasIn = 1; moreWind = .zero; moreFeet = 0; return }
        windAt = s.windTime(at: clock); seasAt = s.seasTime(at: clock)
        windIn = Sky.smooth(0, Self.ease, clock - windAt - SkyView.windLate); seasIn = Sky.smooth(0, Self.ease, clock - seasAt - SkyView.seasLate)
        let h = s.sky.harbor, w = s.sky.weather
        moreWind = w.wind(clock) - Self.air(s, h, windAt, windIn); moreFeet = w.seasFeet(clock) - Self.feet(s, h, seasAt, seasIn)
    }
    private static func air(_ s: SkyView, _ p: Vec, _ t: Double, _ k: Double) -> Vec { k >= 1 ? s.air(at: p, taken: t) : s.air(at: p, taken: t) * k + s.air(at: p, taken: t - SkyView.windEvery) * (1 - k) }
    private static func feet(_ s: SkyView, _ p: Vec, _ t: Double, _ k: Double) -> Double { k >= 1 ? s.feet(at: p, taken: t) : s.feet(at: p, taken: t) * k + s.feet(at: p, taken: t - SkyView.seasEvery) * (1 - k) }

    /// The way the air moves, in knots to the east and to the north, and how high the waves are, in feet.
    public func at(_ p: Vec) -> (wind: Vec, feet: Double) {
        let home = 1 - Sky.smooth(Self.near, Self.far, p.distance(to: sky.sky.harbor))
        return ((Self.air(sky, p, windAt, windIn) + moreWind * home) * (1 / Unit.knot), max(Self.feet(sky, p, seasAt, seasIn) + moreFeet * home, 0.3))
    }
}
