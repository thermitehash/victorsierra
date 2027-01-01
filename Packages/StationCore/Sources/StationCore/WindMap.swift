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
        let s = Self.windSquare, q = Vec((p.x / s).rounded() * s, (p.y / s).rounded() * s), n = q * (1 / Self.windPatch), turn = t / Self.windEvery * 0.37
        func off(_ k: Double) -> Double { (sky.noise(n + Vec(k + turn, k * 2.3)) * 2 - 1) * Self.windOff * Unit.knot }
        let v = sky.weather.wind(sky.when(q, t)) + Vec(off(211.5), off(503.1))
        return WindBarb(knots: Int((v.length / Unit.knot / 5).rounded()) * 5, from: normalizedDegrees(Vec.zero.bearing(to: v) + 180))
    }

    /// The sea map comes from a wave model that is run every hour. SOURCE: Geoscientific Model Development 17, 1023 (2024), the Great Lakes waves system.
    /// GUESS: it is out half an hour later, it is up to a fifth off, and the bay's map is as good.
    public var isIced: Bool { sky.isIced }
    public static let seasEvery = 3600.0
    static let seasLate = 1800.0, seasOff = 0.4
    public func seasTime(at clock: Double) -> Double { ((clock - Self.seasLate) / Self.seasEvery).rounded(.down) * Self.seasEvery }
    public func seasTime(by past: Double, at clock: Double) -> Double { min((past / Self.seasEvery).rounded(.down) * Self.seasEvery, seasTime(at: clock)) }
    /// How high the waves are at a place by that map, in whole feet, or nothing where ice covers the lake. Forecasts leave the waves out then too.
    public func seas(at p: Vec, taken t: Double) -> Int? {
        guard !sky.isIced else { return nil }
        let n = p * (1 / Self.windPatch), k = 1 + (sky.noise(n + Vec(811.3 + t / Self.seasEvery * 0.37, 97.7)) - 0.5) * Self.seasOff
        return max(Int((sky.weather.seasFeet(sky.when(p, t)) * k).rounded()), 1)
    }
}
