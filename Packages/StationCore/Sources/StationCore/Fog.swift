import Foundation

/// How fast boats go when nobody can see. Heather asked why a small boat ran at 16 knots, and why nobody close by answered.
extension Game {
    var isThickFog: Bool { state.weather.visibilityNM < Tuning.thickFog }
    func transitKnots(seasFeet s: Double) -> Double { min(Tuning.transitKnots(seasFeet: s), isThickFog ? Tuning.fogTransitKnots : 99) }
    func smallKnots(seasFeet s: Double) -> Double { min(Tuning.smallKnots(seasFeet: s), isThickFog ? Tuning.fogSmallKnots : 99) }
    func searchKnots(seasFeet s: Double) -> Double { min(Tuning.searchKnots(seasFeet: s), isThickFog ? Tuning.fogSearchKnots : 99) }
    /// Harbor One's crew may say no to the fog. The answer stays the same for the whole case.
    func fogKeepsIn(_ o: Patrol.Owner) -> Bool { isThickFog && o == .city && r("harborFog").chance(Tuning.harborStaysIn) }
}
