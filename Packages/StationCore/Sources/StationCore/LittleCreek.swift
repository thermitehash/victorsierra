import Foundation

// The nine cases that only Little Creek has, beside the boat taking on water at the bridge. Each starts from a real rescue there, listed in docs/SOURCES.md.
// The people, the boats, the numbers and what happens are invented. This file has what is hidden and what the station can work out from what it was told.

extension CaseKind {
    /// Little Creek's ten, easiest first. `allCases` stays the list at Ludington.
    public static let littleCreek: [CaseKind] = [.crossing, .squall, .sinking, .rocks, .cruise, .collier, .truck, .swimmers, .lynnhaven, .offshore]
    /// The cases that no other station gets.
    public var isBay: Bool { switch self { case .crossing, .squall, .rocks, .cruise, .truck, .lynnhaven, .offshore, .swimmers, .collier: true; default: false } }
    /// Someone has to be searched for, at least in some of them.
    var isBaySearch: Bool { [.rocks, .truck, .lynnhaven, .offshore, .swimmers].contains(self) }
    public static func all(at coast: Coast.ID) -> [CaseKind] { coast == .littlecreek ? littleCreek : allCases }
}

/// What only these cases keep.
struct Bay: Codable, Equatable {
    /// When time runs out: the ship is on them, the patient gets worse, their grip fails, or the next high water.
    var end = 0.0
    /// The twist that has to be found out: someone missing, someone holding on to a piling, a paddler who never went in, a tank taking water.
    var flag = false
    /// Which way a ship is going, or how a sailboat wanders.
    var course = 0.0
    /// When something started: the ship slowing down, the transfer, the tugs arriving, the ship floating free.
    var held: Double?, busy: Double?, tugs: Double?, afloat: Double?
    /// Where the empty kayak was picked up, and when.
    var kayak: Story.Known?
    /// The phone was still heard near the inlet at this time.
    var heard: Double?
    /// The way they went out, once the family has said it.
    var knowsWay = false
    /// The cutter has them aboard.
    var onCutter = false
}

extension Tuning {
    // MARK: Little Creek's cases. All GUESSES unless a source is given.
    /// How long a container ship can hold back in the channel before it has to come on.
    static let shipHolds = 40.0 * 60
    /// SOURCE for the idea: a boat makes the transfer in the calm water a ship makes on its sheltered side, the lee.
    static let transferMinutes = 9.0, roughAlongside = 4.0
    /// SOURCE: a coal ship grounded off Virginia Beach on January 10, 2019 "refloated on the rising tide" (content.govdelivery.com/accounts/USDHSCG/bulletins/2275f5e).
    static let tugMinutes = 70.0
    static let beachCrewMinutes = 7.0...11.0, beachCrewReach = 380.0, droneReach = 1500.0
    static let cutterKnots = 24.0
}

extension Story {
    private static func at(_ latitude: Double, _ longitude: Double) -> Vec { SeaChart.littlecreek.position(latitude: latitude, longitude: longitude) }
    /// SOURCE for the island: Coast Pilot 3, chapter 9, the tunnel opening at 36°58'28" N 76°06'33" W lies between the first two islands.
    static let secondIsland = at(36.9837, -76.1054)
    static let inlet = at(36.9176, -76.0905)
    /// The bridge the truck left: the two stretches between the south shore and the third island.
    private static func onTheBridge(_ r: inout SeededRandom) -> Vec {
        let line = Coast.now.trestles[r.chance(0.5) ? 0 : 1], i = Int(r.uniform(0, Double(line.count) - 1.01)); return line[i] + (line[i + 1] - line[i]) * r.uniform(0.15, 0.85)
    }

    static func bay(_ kind: CaseKind, _ r: inout SeededRandom, _ given: Weather?) -> (Weather, Truth, Story, Double)? {
        let c = SeaChart.now
        func steady(_ months: [Int], _ knots: ClosedRange<Double>, from: ClosedRange<Double> = 0...360, see: [Double] = [10, 8, 6]) -> Weather {
            let wind = r.uniform(knots.lowerBound, knots.upperBound), way = r.uniform(from.lowerBound, from.upperBound)
            return given ?? weather(&r, month: r.pick(months), visibility: r.pick(see)) { _ in wind } from: { _ in way }
        }
        func open(_ a: Double, _ b: Double) -> Double { minute(r.uniform(a, b) * 3600) }
        /// Afloat, and out of the way of the shore for so many hours.
        func drifts(_ t: Truth, _ w: Weather, hours: Double) -> Bool { (1...6).allSatisfy { let k = Double($0) / 6 * hours * 3600; return c.isWater(t.separation + t.person.displacement(w, t.separated, t.separated + k, from: t.separation)) } }
        var bay = Bay()
        switch kind {
        case .crossing:
            // SOURCE for the event: a 48-foot sailboat crossing back and forth ahead of a container ship at about 2 a.m., two miles east of the bridge-tunnel,
            // after 48 hours at sea with a dead autopilot (wavy.com, 2022).
            let w = steady([4, 5, 6, 9, 10, 11], 10...17), t0 = open(1, 4), p = at(36.9585, -76.0725) + Vec(r.uniform(-900, 900), r.uniform(-300, 300))
            guard w.seasFeet(t0) < 4, c.depth(p) > 8 else { return nil }
            var t = truth(.sailboat, at: p, &r, opened: t0, since: t0, reported: p); t.person.isStill = true
            bay.end = t0 + r.uniform(20, 32) * 60; bay.course = r.uniform(0, 6)
            return (w, t, located(.sailboat, 4, p, t0, bay), t0)
        case .squall:
            // SOURCE for the event: an 18-foot boat adrift off Ocean View in a squall at about 9 p.m. with six aboard; the boat ended up aground (yahoo.com, 2025).
            let t0 = open(20, 21.8), hit = t0 / 3600, way = r.uniform(325, 375), peak = r.uniform(20, 30), after = r.uniform(13, 18)
            let w = given ?? weather(&r, month: r.pick([5, 6, 7, 7, 8, 8, 9]), visibility: 6) { h in h < hit - 0.7 ? 8 : h < hit + 0.5 ? peak : after } from: { h in h < hit - 0.7 ? 210 : way }
            let p = at(36.982, -76.245) + Vec(r.uniform(-1800, 1800), r.uniform(-700, 900))
            guard c.isWater(p), c.depth(p) > 2, w.seasFeet(t0) < 4.6, Router.route(from: Place.harborEntrance, to: p) != nil else { return nil }
            let t = truth(.powerboat, at: p, &r, opened: t0, since: t0, reported: p)
            var q = p, at = t0; while at < t0 + 5 * 3600, c.isWater(q) { q += t.person.displacement(w, at, at + 60, from: q); at += 60 }
            guard (50...170).contains((at - t0) / 60) else { return nil }
            bay.end = at; bay.flag = r.chance(0.5)      // whether the anchor holds
            return (w, t, located(.powerboat, 6, p, t0, bay), t0)
        case .rocks:
            // SOURCE for the event: a 17-foot boat capsized at Second Island on July 3, 2026; four people had climbed onto the rocks (aol.com, 2026).
            let w = steady([5, 6, 7, 7, 8, 8, 9], 9...15), t0 = open(9, 17)
            guard w.seasFeet(t0) < 4, w.waterC > 17 else { return nil }
            // The first deep water beside the island, on whichever side the tide ran past.
            let side = r.uniform(0, 360); guard let p = stride(from: 60.0, through: 900, by: 30).lazy.map({ secondIsland + Vec.polar(side, $0) }).first(where: { c.depth($0) > 4 }) else { return nil }
            bay.flag = r.chance(0.6)
            let since = t0 - r.uniform(9, 16) * 60, jacket = r.chance(0.7), aboard = bay.flag ? 5 : 4
            var t = truth(.person, at: p, &r, opened: t0, since: since, reported: p, jacket: jacket)
            guard drifts(t, w, hours: 4) else { return nil }
            last(&t, w, r.uniform(0.35, 0.95), float: jacket ? nil : 2.2)
            if bay.flag { t.position = p + t.person.displacement(w, since, t0, from: p) } else { t.person.isStill = true }
            return (w, t, located(.rocks, aboard, p, t0, bay), t0)
        case .cruise:
            // SOURCE for the event: a man of 55 with chest pains on a cruise ship four miles east of Cape Henry, called in at 1:54 a.m., reached at 2:30 and ashore
            // at 3:28 with his wife and a nurse (military.com, April 1, 2016).
            let calm = r.chance(0.7), w = steady([3, 4, 5, 6, 9, 10, 11, 12], calm ? 5...12 : 17...23), t0 = open(0.5, 4.5), p = at(36.925, -75.925) + Vec(r.uniform(-1200, 2500), r.uniform(-1500, 1500))
            guard w.seasFeet(t0) < 8, c.depth(p) > 9, (w.seasFeet(t0) < Tuning.roughAlongside) == calm else { return nil }
            var t = truth(.ship, at: p, &r, opened: t0, since: t0, reported: p); t.person.isStill = true
            bay.end = t0 + r.uniform(75, 130) * 60; bay.course = r.uniform(95, 125)      // outward bound
            return (w, t, located(.ship, 1, p, t0, bay), t0)
        case .truck:
            // SOURCE for the event: a truck went off the bridge on December 29, 2020; Station Cape Charles searched 178 square miles by day (govdelivery.com 2b35f92). The
            // driver was not found. Here the season is warmer, and there is someone to find.
            let w = steady([4, 5, 5, 6, 9, 10, 10, 11], 9...17), t0 = open(7.5, 15), p = onTheBridge(&r)
            guard w.seasFeet(t0) < 4.4, w.waterC > 13, c.depth(p) > 3 else { return nil }
            bay.flag = r.chance(0.35)       // holding on to a piling
            let since = t0 - r.uniform(5, 9) * 60, floats = r.chance(0.55)
            var t = truth(.person, at: p, &r, opened: t0, since: since, reported: p + Vec(r.gaussian(0, 500), r.gaussian(0, 700)), jacket: floats)
            guard c.isWater(t.kayakPosition), drifts(t, w, hours: 3) else { return nil }
            last(&t, w, r.uniform(0.35, 0.95), float: floats ? nil : 1.8)
            if bay.flag { t.person.isStill = true; bay.end = t0 + r.uniform(35, 70) * 60 } else { t.position = p + t.person.displacement(w, since, t0, from: p) }
            var s = Story(target: .person, people: 1); s.bay = bay; s.known = [Known(position: t.kayakPosition, radius: 1500, time: since)]
            return (w, t, s, t0)
        case .lynnhaven:
            // SOURCE for the event: a kayaker left Crab Creek at Lynnhaven Inlet late at night, was due at 3 a.m. and was reported at 10 a.m.; the kayak was found off
            // the ocean front the same day, and he was not (chesapeakebaymagazine.com, 2022).
            let w = steady([6, 7, 7, 8, 8, 9], 4...10), t0 = open(8, 10), left = 900.0 * r.uniform(0, 3).rounded()
            let gone = left + r.uniform(0.6, 2.2) * 3600, way: Double = r.pick([300.0, 330, 20, 50]), p = inlet + Vec.polar(way + r.gaussian(0, 10), min((gone - left) * 0.9, r.uniform(1.0, 2.2) * Unit.nm))
            guard w.waterC > 22, c.depth(p) > 2, c.toLand(p) > 700 else { return nil }
            let jacket = r.chance(0.8)
            var t = truth(.person, at: p, &r, opened: t0, since: gone, reported: inlet, jacket: jacket); t.launchTime = left
            bay.course = way; bay.flag = r.chance(0.027)      // about one case in eight, since most of the others drift out of reach and are drawn again
            let kayak = Drifter(.emptyKayak, current: t.person.current, &r); t.kayak = kayak
            // Afloat the whole way, and still where a search can go.
            func isAfloat(_ i: Int) -> Bool {
                let k: Double = gone + (t0 + 3 * 3600 - gone) * Double(i) / 12
                let q: Vec = p + t.person.displacement(w, gone, k, from: p), n: Vec = p + kayak.displacement(w, gone, k, from: p)
                return c.isWater(q) && c.isWater(n) && c.contains(q + Vec(4000, 0))
            }
            guard bay.flag || (1...12).allSatisfy(isAfloat) else { return nil }
            if bay.flag { t.fate = .neverLaunched }
            last(&t, w, r.uniform(0.6, 0.98), float: jacket ? nil : 4)
            guard bay.flag || t.death > t0 + 2.5 * 3600 else { return nil }
            t.position = p + t.person.displacement(w, gone, t0, from: p)
            var s = Story(target: .person, people: 1); s.bay = bay; s.known = [Known(position: inlet, radius: 900, time: left)]
            return (w, t, s, t0)
        case .offshore:
            // SOURCE for the event: a 57-foot boat sank 34 miles off on June 12, 2025; two men in a raft with an emergency beacon were picked up by a passing cutter less than
            // an hour after their call and handed to Little Creek's boat (news.uscg.mil 4215577). The game's chart ends about 27 miles out.
            let w = steady([4, 5, 6, 6, 7, 8, 9, 10], 9...16), t0 = open(7, 15), p = at(r.uniform(36.70, 36.86), r.uniform(-75.62, -75.53))
            guard w.seasFeet(t0) < 5.5, c.depth(p) > 10, Router.route(from: Place.harborEntrance, to: p) != nil else { return nil }
            let said = p + Vec(r.gaussian(0, 2600), r.gaussian(0, 2600)); guard c.isWater(said), c.contains(said) else { return nil }
            var t = truth(.raft, at: p, &r, opened: t0, since: t0, reported: said); t.exhaustion = 1e9
            guard (1...6).allSatisfy({ c.contains(p + t.person.displacement(w, t0, t0 + Double($0) * 2400, from: p)) }) else { return nil }
            t.position = p; bay.flag = r.chance(0.6)      // another boat hears the broadcast
            var s = Story(target: .raft, people: Int(r.uniform(2, 4.99))); s.bay = bay; s.turns = 3; s.known = [Known(position: said, radius: 2.8 * Unit.nm, time: t0)]
            return (w, t, s, t0)
        case .swimmers:
            // SOURCE for the event: three swimmers in trouble off Virginia Beach at about 8:30 p.m. on September 21, 2024; one was found on the beach (news.uscg.mil 3913570).
            let w = steady([6, 7, 7, 8, 8, 9, 9], 7...14), t0 = open(20, 21.5), y = at(r.uniform(36.830, 36.885), -76).y
            guard w.seasFeet(t0) < 4, w.waterC > 19 else { return nil }
            var p = Vec(at(36.85, -75.95).x, y); while c.isWater(p) { p.x -= 25 }; p.x += r.uniform(180, 420)
            guard c.isWater(p) else { return nil }
            let since = t0 - r.uniform(4, 8) * 60
            var t = truth(.person, at: p, &r, opened: t0, since: since, reported: p, jacket: false)
            // The rip carried them out; after that they go with the tide and the wind.
            t.position = p + t.person.displacement(w, since, t0, from: p); guard c.isWater(t.position), drifts(t, w, hours: 1.5) else { return nil }
            let lasts = r.uniform(38, 95) * 60; t.exhaustion = t0 + lasts * 0.8; t.death = t0 + lasts
            var s = Story(target: .person, people: 2); s.bay = bay; s.known = [Known(position: p + Vec(r.gaussian(0, 80), r.gaussian(0, 200)), radius: 350, time: since)]
            return (w, t, s, t0)
        case .collier:
            // SOURCE for the event: a 958-foot coal ship aground 2.5 miles east of Virginia Beach on January 10, 2019, with 26 aboard (govdelivery.com 2275f5e).
            let w = steady([1, 2, 3, 4, 5, 9, 10, 11, 12], 5...14), t0 = open(5, 14), p = at(r.uniform(36.845, 36.875), r.uniform(-75.935, -75.915))
            guard w.seasFeet(t0 + 6 * 3600) < 4.5, c.depth(p) > 6, let high = highWater(w, after: t0 + 100 * 60), high < t0 + 7 * 3600 else { return nil }
            var t = truth(.ship, at: p, &r, opened: t0, since: t0, reported: p); t.person.isStill = true
            bay.end = high; bay.flag = r.chance(0.3)
            return (w, t, located(.ship, 26, p, t0, bay), t0)
        default: return nil
        }
    }
    /// The next time the sea is highest.
    static func highWater(_ w: Weather, after t: Double) -> Double? {
        guard let tide = Coast.now.tide else { return nil }
        func h(_ t: Double) -> Double { tide.moment(t, w).height }
        return stride(from: (t / 300).rounded(.up) * 300, to: t + 14 * 3600, by: 300).first { h($0) > h($0 - 300) && h($0) >= h($0 + 300) }
    }
    private static func located(_ k: Target, _ people: Int, _ p: Vec, _ t: Double, _ b: Bay) -> Story {
        var s = Story(target: k, people: people); s.known = [Known(position: p, radius: 60, time: t)]; s.isLocated = true; s.bay = b; return s
    }
    /// How long they last, from the published range for this water. `float` is for someone with something to hold, or a strong swimmer, but no life jacket. GUESS.
    private static func last(_ t: inout Truth, _ w: Weather, _ u: Double, float: Double?) {
        let h = Survival.hours(waterC: w.waterC, .street), tired = Survival.sample(h.exhaustion, u) * 3600
        t.exhaustion = t.separated + tired
        t.death = float.map { t.separated + min(tired * $0 / 2, 6 * 3600) } ?? t.separated + Survival.sample(h.survival, u) * 3600
        if float != nil { t.exhaustion = t.separated + (t.death - t.separated) * 0.85 }
    }
}

extension Belief {
    /// Guesses at where they are, from nothing but what the station has been told.
    static func bayStarts(_ s: GameState, _ story: Story, _ r: inout SeededRandom) -> [Guess] {
        let chart = SeaChart.now, w = s.weather, n = Tuning.particleCount, b = story.bay ?? Bay(), k = story.known.last!, sd = k.radius / Tuning.ninetyPercent
        let jacket = s.evidence.compactMap { if case .wearsLifeJacket(let j) = $0 { j } else { nil } }.last
        func current() -> Vec { Vec(r.gaussian(0, Tuning.currentResidual), r.gaussian(0, Tuning.currentResidual)) }
        var out: [Guess] = []
        guard s.kind == .lynnhaven, story.known.count == 1 else {
            for _ in 0..<n {
                let p = k.position + Vec(r.gaussian(0, sd), r.gaussian(0, sd)); guard chart.isWater(p) else { continue }
                var d = Drifter(s.sought == .person ? (jacket ?? r.chance(0.5)) ? .personInJacket : .person : s.sought.leeway, current: current(), &r); if story.isLocated { d.isStill = true }
                out.append(Guess(position: p, drifter: d, weight: 1, ashore: false, separated: k.time))
            }
            return out
        }
        // They paddled out of the inlet some time after midnight, one of a few ways, and went in somewhere along it.
        var tries = 0
        while out.count < n, tries < 80 * n {
            tries += 1
            let gone = k.time + r.uniform(0.5, 2.6) * 3600; if let h = b.heard, gone < h, r.chance(0.9) { continue }
            let way = b.knowsWay ? b.course + r.gaussian(0, 14) : r.pick([300.0, 330, 20, 50]) + r.gaussian(0, 16), p = k.position + Vec.polar(way, min((gone - k.time) * 0.9, r.uniform(0.8, 2.4) * Unit.nm))
            guard chart.isWater(p), chart.toLand(p) > 400 else { continue }
            let v = current()
            if let y = b.kayak {
                let off = (p + Drifter(.emptyKayak, current: v, &r).displacement(w, gone, y.time, from: p)).distance(to: y.position) / 1300; if off > 3.5 || !r.chance(max(exp(-off * off / 2), 0.0005)) { continue }
            }
            out.append(Guess(position: p, drifter: Drifter((jacket ?? r.chance(0.6)) ? .personInJacket : .person, current: v, &r), weight: 1, ashore: false, separated: gone))
        }
        return out
    }
}
