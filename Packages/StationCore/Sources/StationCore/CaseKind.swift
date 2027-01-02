import Foundation

/// The kinds of case the station gets, easiest first. A saved case with none is the empty kayak, the only kind before build 10.
public enum CaseKind: String, Codable, CaseIterable, Sendable {
    case kayak, disabled, breakwater, sinking, overdue, ice
    // Added in build 14, easiest first
    case tug, pier, floatie, fire, hoax, overboard
    /// Little Creek's own, see LittleCreek.swift.
    case crossing, squall, rocks, cruise, truck, lynnhaven, offshore, swimmers, collier
    /// Ludington's list. Each other coast has its own, see `all(at:)`.
    public static var allCases: [CaseKind] { [.kayak, .disabled, .breakwater, .sinking, .overdue, .ice, .tug, .pier, .floatie, .fire, .hoax, .overboard] }
    public var title: String {
        switch self {
        case .kayak: "Empty kayak adrift"
        case .disabled: "Engine dead, storm coming"
        case .breakwater: "Swept off the breakwater"
        case .sinking: "Boat taking on water"
        case .overdue: "Overdue sailboat"
        case .ice: "Ice fishermen adrift"
        case .crossing: "Sailboat in front of a ship"
        case .squall: "Six adrift in a squall"
        case .rocks: "Capsized at Second Island"
        case .cruise: "Chest pains on a cruise ship"
        case .truck: "Truck through the rail"
        case .lynnhaven: "Kayaker out of Lynnhaven"
        case .offshore: "Sinking far offshore"
        case .swimmers: "Swimmers at night"
        case .collier: "Coal ship aground"
        case .tug: "Sick sailor on a tug"
        case .pier: "Boat hits the pier in fog"
        case .floatie: "Children blown out on a raft"
        case .fire: "Boat on fire"
        case .hoax: "A mayday with nobody there"
        case .overboard: "Person overboard"
        }
    }
    /// What makes it hard, for the list of cases that testers can pick from.
    public var about: String {
        switch self {
        case .kayak: "Work out where the paddler went in, then search."
        case .disabled: "Nobody is hurt yet. Tow them, or take them off?"
        case .breakwater: "Only minutes, and the callers don't agree."
        case .sinking: "A failing radio, a raft, and someone in the water."
        case .overdue: "No distress call. Find out where to look first."
        case .ice: "Your boat can't reach them."
        case .crossing: "A ship that can't stop, and a sailboat that won't answer."
        case .squall: "An open boat, a dead engine, and the beach downwind."
        case .rocks: "Four on the rocks. Was that everyone?"
        case .cruise: "By boat or by helicopter? The sea and the doctor decide."
        case .truck: "The driver got out. The tide has him now."
        case .lynnhaven: "Hours overdue, with two turns of the tide to work out."
        case .offshore: "A raft past the edge of your boat's reach."
        case .swimmers: "It's dark, and there are only minutes."
        case .collier: "Nobody is hurt. Wait for the tide, or push?"
        case .tug: "Lift him off, or bring the tug in? The weather is closing."
        case .pier: "Minutes from your dock, and nobody can see. Is the count right?"
        case .floatie: "A light raft and a wind off the land."
        case .fire: "Stay aboard or jump? And who is closest?"
        case .hoax: "One call for help. Then nothing."
        case .overboard: "Nobody knows when it happened."
        }
    }
}

/// What a search is looking for. Each drifts and shows up differently.
enum Target: String, Codable, Sendable {
    case person, raft, sailboat, powerboat, floe, ship, toy
    /// People standing on rocks. Little Creek only.
    case rocks
    var leeway: Leeway {
        switch self {
        case .person: .person
        case .raft: .raft
        case .sailboat: .sailboat
        case .powerboat: .powerboat
        case .floe: .floe
        case .ship: .powerboat          // under way, so never used to drift
        case .toy: .toy
        case .rocks: .sailboat      // they stay where they are
        }
    }
    /// Sweep width in nautical miles at 1, 3, 5 and 10 miles of visibility, from a small boat and from a helicopter at 300 feet.
    /// SOURCE: SAR Addendum M16130.2D, tables H-19 and H-15: person, raft for 4, sailboat of 30 feet, power boat of 20 to 33 feet.
    /// The floe with people on it uses the raft for 10. GUESS.
    func table(air: Bool) -> [Double] {
        switch self {
        case .person: air ? [0.1, 0.1, 0.1, 0.1] : [0.2, 0.2, 0.3, 0.3]
        case .raft: air ? [0.5, 1.2, 1.6, 2.2] : [0.7, 1.7, 2.2, 3.1]
        case .sailboat: air ? [0.8, 2.7, 4.2, 6.8] : [0.9, 2.1, 3.2, 5.3]
        case .powerboat: air ? [0.7, 2.2, 3.2, 4.8] : [0.8, 1.6, 2.4, 3.7]
        case .floe: air ? [0.6, 1.5, 2.1, 3.0] : [0.8, 2.0, 2.8, 4.0]
        case .ship: [2, 5, 8, 12]
        // A bright beach raft with two children on it. Half of a life raft for one. GUESS.
        case .toy: air ? [0.3, 0.7, 0.9, 1.2] : [0.4, 0.8, 1.0, 1.4]
        // GUESS: people on an island show only from close by.
        case .rocks: air ? [0.5, 0.8, 1.0, 1.2] : [0.5, 0.8, 1.0, 1.2]
        }
    }
}

extension Leeway {
    // SOURCE: SAR Addendum M16130.2D, table H-3. Knots are turned into m/s, the divergence angle into a cross slope, and the
    // standard error into a spread. A cross slope is the down slope times the sine of the published angle, about halved. GUESS for that step.
    /// Life raft with a shallow ballast system and a canopy, no drogue: 3.2 percent less 0.02 knots, 22 degrees.
    static let raft = Leeway(downSlope: 0.032, downOffset: -0.01, downSpread: 0.05, crossSlope: 0.006, crossSpread: 0.05)
    /// Mono-hull sailboat with a fin keel, 4 percent, 48 degrees.
    static let sailboat = Leeway(downSlope: 0.040, downOffset: 0, downSpread: 0.12, crossSlope: 0.012, crossSpread: 0.08)
    /// Center console sport boat: 6 percent less 0.09 knots, 22 degrees.
    static let powerboat = Leeway(downSlope: 0.060, downOffset: -0.046, downSpread: 0.05, crossSlope: 0.008, crossSpread: 0.05)
    /// Drifting ice goes at about 2 percent of the wind. The current already counts for more than half of that. SOURCE: Nansen's rule.
    static let floe = Leeway(downSlope: 0.008, downOffset: 0, downSpread: 0.04, crossSlope: 0.002, crossSpread: 0.03)
}

extension Spotting {
    /// The strip one searcher effectively covers for this target.
    static func sweepWidth(_ w: Weather, _ t: Double, _ target: Target, lifeJacket: Double, air: Bool = false, table: [Double]? = nil) -> Double {
        if target == .person, !air, table == nil { let s = sweepWidth(w, t, lifeJacket: lifeJacket); return w.visibilityNM < 0.5 ? max(s, Tuning.fogHearing) : s }
        let v = table ?? target.table(air: air), at = [1.0, 3, 5, 10], see = min(max(w.visibilityNM, 1), 10)
        let i = at.dropLast().lastIndex { $0 <= see }!, k = (see - at[i]) / (at[i + 1] - at[i])
        var s = (v[i] + (v[i + 1] - v[i]) * k) * Unit.nm
        // The note under table H-15: four times wider for a person known to wear a life jacket, seen from the air.
        if target == .person { s *= 1 + 3 * lifeJacket }
        func fade(_ x: Double, _ a: Double, _ b: Double) -> Double { min(max((x - a) / (b - a), 0), 1) }
        let wind = w.windKnots(t), seas = w.seasFeet(t), isSmall = ![.sailboat, .ship].contains(target)
        let m = max(fade(wind, 12, 17), fade(seas, 2, 3.5)), rough = max(fade(wind, 22, 27), fade(seas, 4.5, 5.5))
        // SOURCE: table H-10: half and a quarter for people, rafts and boats under 30 feet, nine tenths for anything larger.
        s *= isSmall ? 1 - (1 - Tuning.sweepModerate) * m - (Tuning.sweepModerate - Tuning.sweepRough) * rough : 1 - 0.1 * m
        if table != nil { return s }        // the search plane, which does the rest itself
        if air { return airAided(s, target, w, t, lifeJacket: lifeJacket) }
        // GUESS: at night a boat has its searchlight.
        if w.isDark(t) { s *= target == .sailboat ? 0.2 : Tuning.sweepNight }
        // In thick fog nobody sees farther than the fog lets them, but a group can be heard.
        return w.visibilityNM < 1 ? max(min(s, 1.4 * w.visibilityNM * Unit.nm), Tuning.fogHearing) : s
    }
}
