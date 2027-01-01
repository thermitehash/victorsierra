import Foundation

/// What the rescue aircraft searches with: eyes by day, goggles and a searchlight after dark, and a heat camera at any hour. The crew chooses, as real crews
/// do, so the player never has to. Sources and guesses are in docs/SOURCES.md, "What the aircraft can see".
public struct AirLook: Equatable, Sendable {
    public let light: Bool, goggles: Bool, camera: Bool
    /// The light would only shine back at the crew.
    public let fogged: Bool
    /// Right over someone, close enough that fog matters little.
    public let isOver: Bool
    /// For the aircraft's page.
    public var words: String {
        if isOver { return ([light ? "Searchlight on" : "Close enough to see them"] + (goggles ? ["night goggles"] : []) + ["heat camera on"]).joined(separator: ", ") + "." }
        let first = light ? "Searchlight on" : goggles ? (fogged ? "Searchlight off, fog throws it back" : "Searchlight off") : fogged ? "Little to see in this fog" : "Searching by eye"
        return ([first] + (goggles ? ["night goggles"] : []) + (camera ? [fogged ? "heat camera on, but this fog hides most of it" : "heat camera on"] : [])).joined(separator: ", ") + "."
    }
}

enum NightSearch {
    /// SOURCE: goggle searches are flown with the light on "except under damp and/or foggy conditions (resulting in excessive backscatter)" (DTIC ADA376017).
    /// Where that begins is a GUESS: the lowest step of visibility in table H-32a.
    static let lightNeeds = 0.5
    static func usesLight(_ w: Weather, _ t: Double) -> Bool { w.isDark(t) && w.visibilityNM >= lightNeeds }

    /// Straight lines between the steps of a published table, so that a small change never jumps the result.
    private static func between(_ x: Double, _ p: [(Double, Double)]) -> Double {
        guard x > p[0].0 else { return p[0].1 }
        guard let i = p.indices.dropLast().first(where: { x <= p[$0 + 1].0 }) else { return p.last!.1 }
        return p[i].1 + (p[i + 1].1 - p[i].1) * (x - p[i].0) / (p[i + 1].0 - p[i].0)
    }

    /// Sweep width with goggles, in nautical miles, for four people looking.
    /// SOURCE: SAR Addendum M16130.2D, tables H-32, H-32a and H-32b. The floe uses the raft for ten, the toy a boat of 8 to 12 feet, and a ship the largest boat. GUESS.
    static func goggles(_ target: Target, lit: Bool, lifeJacket: Double, _ w: Weather, _ t: Double) -> Double {
        let isPerson = target == .person, seas = w.seasFeet(t)
        let base: Double = switch target {
        case .person: lit ? 0.05 + 0.55 * lifeJacket : 0.01 + 0.09 * lifeJacket
        case .raft: lit ? 0.9 : 0.8
        case .sailboat: lit ? 1.8 : 1.6
        case .powerboat: lit ? 1.2 : 1.1
        case .floe: lit ? 1.2 : 1.1
        case .ship: lit ? 2.5 : 2.3
        case .toy, .rocks: 0.4
        }
        // The game has no moon, so it is always the row without one. Cloud counts as the middle row. Above 6 feet the table ends, and halving it by 8 is a GUESS.
        let moon = isPerson ? (lit ? 0.9 : 0.7) : lit ? 0.88 : 0.76
        let see = between(w.visibilityNM, isPerson ? (lit ? [(0.5, 0.6), (1.25, 0.8), (2, 1)] : [(0.5, 0.3), (1.25, 0.7), (2, 1)]) : [(0.5, 0.57), (1.25, 0.83), (2, 1)])
        let high = isPerson ? (lit ? (1.2, 0.8) : (1.7, 0.5)) : (1.28, 0.74)
        let waves = between(seas, [(1.5, high.0), (3, 1), (4.5, high.1), (6, high.1), (8, high.1 / 2)])
        // Whitecaps by wind: none to 6 knots, a few from 7, many from 17. SOURCE for that: the Beaufort scale.
        let caps = isPerson ? (lit ? (1.1, 0.9) : (1.3, 0.8)) : (1.13, 0.87)
        return base * moon * see * (waves + between(w.windKnots(t), [(6, caps.0), (11, 1), (17, caps.1)])) / 2
    }

    /// How far the camera sees through the air, in nautical miles, for what the eye sees by day.
    /// SOURCE: FLIR, "Can thermal imaging see through fog and rain?": far better than the eye in thin fog, and no better in thick fog. The figures between are a GUESS.
    static func heatReach(_ visibilityNM: Double) -> Double { between(visibilityNM, [(0, 0), (0.33, 0.33), (0.66, 1.6), (2, 8), (10, 20)]) }

    /// Sweep width with the heat camera, in nautical miles.
    /// SOURCE: no sweep width has been published for an aircraft's heat camera, so the Addendum (H.5.5.9 and figure H-23) works it out from how far off the operator is
    /// sure to see something: twice the sine of half the angle it covers, times that distance, here for 90 degrees. The distances are GUESSES, kept short because
    /// it looks through a narrow window and is "of limited use as a pure search tool" (Air Operations Manual M3710.1F, B-5).
    static func heat(_ target: Target, _ w: Weather, _ t: Double) -> Double {
        let sure: Double = switch target { case .person: 0.11; case .raft: 0.7; case .sailboat: 1.0; case .powerboat: 0.85; case .floe: 0.85; case .ship: 3; case .toy, .rocks: 0.35 }
        let through = heatReach(w.visibilityNM); guard through > 0 else { return 0 }
        // By day the sun warms everything else too. GUESS. High waves hide things from it as they do from the light.
        return 2 * sin(.pi / 4) / (1 / sure + 1 / through) * (w.isDark(t) ? 1 : 0.5) * between(w.seasFeet(t), [(3, 1), (4.5, 0.8), (6, 0.8), (8, 0.4)])
    }
}

extension Spotting {
    /// The strip the aircraft covers after dark or in fog, in metres. The best of what it carries counts alone: "the most effective sensor should be favored" (H.5.5.10).
    static func airAided(_ byEye: Double, _ target: Target, _ w: Weather, _ t: Double, lifeJacket: Double) -> Double {
        // Nobody hears a shout from a helicopter, so unlike a boat's crew they have only what they see.
        let eye = w.isDark(t) ? NightSearch.goggles(target, lit: NightSearch.usesLight(w, t), lifeJacket: lifeJacket, w, t) * Unit.nm : byEye
        return max(w.visibilityNM < 1 ? min(eye, 1.4 * w.visibilityNM * Unit.nm) : eye, NightSearch.heat(target, w, t) * Unit.nm)
    }
}

extension Tuning {
    /// SOURCE: with the big searchlight fitted, the right fuel tank comes off, which costs "approximately 30 minutes of fuel" (M3710.1F, C.4.f). That every night flight carries it is a GUESS.
    static let lightCostsHours = 0.5
}

extension Game {
    /// When the aircraft has to start home.
    func heloLeaves(_ a: Asset) -> Double {
        let from = a.since ?? state.clock
        let fuel = from + (Tuning.heloHours - (state.weather.isDark(from) ? Tuning.lightCostsHours : 0)) * 3600
        // With a second tank, the crew's own hours may run out first.
        return (state.flight?.fuel?.stops ?? 0) > 0 ? min(fuel, crewLeaves(a)) : fuel
    }
    /// What the aircraft is looking with right now. Nil while it is only flying somewhere.
    public func look(of a: Asset) -> AirLook? {
        guard a.kind == .helicopter, !isClosed, [.searching, .working].contains(a.phase) else { return nil }
        let w = state.weather, t = state.clock, dark = w.isDark(t)
        // Over someone it lights them up in any weather: from there it is close enough.
        return AirLook(light: a.phase == .working ? dark : NightSearch.usesLight(w, t), goggles: dark, camera: true, fogged: w.visibilityNM < NightSearch.lightNeeds, isOver: a.phase == .working)
    }
    /// What the heat camera has in its window, once the crew has reported it. Nil while there is only water, so the picture never gives anything away.
    public var heatSubject: HeatSubject? {
        guard let a = state.flight?.assets.last(where: { $0.kind == .helicopter && $0.phase == .working }), let k = a.sighted else { return nil }
        switch k { case .person, .rocks: return .person; case .raft, .toy: return .raft; case .floe: return .ice; case .powerboat, .sailboat, .ship: return .boat }
    }
}
public enum HeatSubject: Sendable { case person, raft, boat, ice }

extension Lesson {
    static let aircraft = Lesson(id: "aircraft", title: "What the aircraft can see", steps: [
        "At night the crew wears goggles that brighten what little light there is. They also carry a searchlight. Its beam is narrow, so they sweep it across the water ahead.",
        "Reflective tape shines back at that light. In the published tables, someone in a life jacket shows up twelve times better than someone without one. So always ask about life jackets.",
        "The heat camera is called FLIR, for forward looking infrared. It sees warmth, day or night. But it looks through a narrow window, and a person in the water shows little more than a head.",
        "Fog stops most of it. In thin fog the camera sees farther than your eyes. In thick fog it does no better, and the searchlight shines back at the crew. They can still try, but they will miss a lot.",
    ], sources: ["Search and Rescue Manual Addendum, tables H-32 and H-34, and H.5.5.9", "Air Operations Manual, appendix B", "DTIC ADA376017", "FLIR, seeing through fog and rain"], kinds: Set(CaseKind.allCases).subtracting([.tug, .disabled, .cruise]), priority: { g, _ in
        let hard = g.state.weather.isDark(g.clock) || g.isThickFog
        return !hard ? 0 : g.assets.contains { $0.kind == .helicopter && $0.isOut } ? 84 : 16
    }, here: { g, _ in
        let w = g.state.weather
        return g.isThickFog ? "You can see about \(Int((w.visibilityNM * Unit.nm / 0.9144 / 50).rounded()) * 50) yards. The aircraft will see little more." : w.isDark(g.clock) ? "It's dark, and you can see about \(Int(w.visibilityNM)) miles. The searchlight will work." : nil
    }, isUnvoiced: true)
}
