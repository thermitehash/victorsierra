import Foundation

// Six more kinds of case at Ludington, each after a real event nearby. The people, the boats and the details are invented.
// SOURCES for the events and for what a watch does in each are in docs/SOURCES.md, "The six newer Ludington cases".

extension CaseKind {
    /// Built after build 13. How they run is in LudingtonPlay.swift.
    var isNewer: Bool { [.tug, .pier, .floatie, .fire, .hoax, .overboard].contains(self) }
    /// A group in one place and one person in another, so there are two things to find.
    var hasTwoSearches: Bool { self == .sinking || self == .pier }
    /// Whoever finds them has everyone.
    var isOneSearch: Bool { [.kayak, .breakwater, .floatie, .overboard].contains(self) }
    /// Close beside the breakwater, where a few hundred yards is a long way.
    public var isClose: Bool { self == .breakwater || self == .pier }
}

extension Story {
    /// What only the six newest kinds need. All of it is saved.
    struct More: Codable, Equatable {
        /// Where whatever is adrift has been, every few minutes, for the chart at the end.
        var trail: [Vec] = []
        // Sick sailor on a tug
        var grave = false, closes: Double?, course: String?, heading = 0.0, turnTo: Double?, route: [Vec] = [], advice: Bool?, deck = false, steady: Double?, wasTurned = false, moored: Double?, diverted = false, saidWorse = 0
        // Boat hits the pier in fog
        /// Where a passing motorboat picked the group up. Added in build 20, so optional.
        var pickedUp: Vec?
        var said = 0, countKnown = false, phoneGone = 0.0, heard: Known?, trap = false, byBoat = false
        /// Whose boat that was: "Patrol" or "Harbor", or nil for the motorboat. Added in build 22.
        var picker: String?
        // Children blown out on a raft
        var offAt: Double?, isOff = false, swimmer: Drifter?, toyFound: Known?, toyAt: Vec?
        // Boat on fire
        var spreads = false, smoky = false, jumpAt = 0.0, inWater: Double?, wasForced = false, holder: String?, asked: Double?, knowsSmoke = false
        /// What is left of the boat once everyone is off. Added in build 22, so optional.
        var wreck: Wreck?
        // A mayday with nobody there
        var isReal = false, radioFound = false
        // Overboard at night
        var track: [Vec] = [], along = 0.0, knots = 0.0, lastSeen = 0.0
    }
}

extension Tuning {
    // MARK: The six newest cases. All GUESSES unless a source is named.
    /// SOURCE for the distances and runways: Manistee County-Blacker Airport, 5,501 and 2,721 feet, three miles from Manistee (airnav.com/airport/KMBL).
    /// `tugTurn` is degrees a second: a tug with a barge on her bow comes about in about six minutes. GUESS.
    static let surgeonMinutes = 3.0...5.0, tugKnots = 8.0, tugSlowKnots = 3.0, tugTurn = 30.0 / 60, turnMinutes = 9.0, tugBerthKnots = 3.0, tugMoorMinutes = 5.0, tugOwnMind = 45 * 60.0
    static let manifestMinutes = 6.0...10.0, passerMinutes = 9.0...16.0, passerOdds = 0.5
    static let rangerMinutes = 6.0...12.0, rangerReach = 4.0
    static let helpfulOdds = 0.8, fireBoatOdds = 0.85, fireBoatReach = 9.0
    static let lightMinutes = 25.0...40.0, rampMinutes = 12.0...20.0, replaySeconds = 60.0...100.0, realOdds = 0.25
    static let retraceKnots = 10.0
    /// In thick fog the crew stops the engines and listens, which finds a shouting person about this far to each side.
    static let fogHearing = 110.0
}

extension Leeway {
    /// A light beach raft with children on it: nothing under the water to hold it back. Taken as a life raft with no ballast, canopy or drogue: 5.7
    /// percent plus 0.21 knots, 24 degrees (Allen and Plourde 1999). That row was not checked against the printed table, and using it for a toy is a GUESS.
    static let toy = Leeway(downSlope: 0.057, downOffset: 0.108, downSpread: 0.08, crossSlope: 0.012, crossSpread: 0.07)
}

extension Story {
    /// A point this many metres along a line of straight pieces.
    static func along(_ path: [Vec], _ s: Double) -> Vec {
        var left = max(s, 0)
        for (a, b) in zip(path, path.dropFirst()) { let l = a.distance(to: b); if left <= l { return a + (b - a) * (left / max(l, 1)) }; left -= l }
        return path.last!
    }

    static func newer(_ kind: CaseKind, _ r: inout SeededRandom) -> (Weather, Truth, Story, Double)? {
        switch kind {
        case .tug: tug(&r)
        case .pier: pier(&r)
        case .floatie: floatie(&r)
        case .fire: fire(&r)
        case .hoax: hoax(&r)
        default: overboard(&r)
        }
    }

    private static func tug(_ r: inout SeededRandom) -> (Weather, Truth, Story, Double)? {
        let wind = r.uniform(20, 26), from = r.uniform(225, 330), open = minute(r.uniform(9, 19) * 3600)
        let w = weather(&r, month: r.pick([9, 9, 10, 10]), visibility: r.pick([6, 4, 4])) { _ in wind } from: { _ in from }
        guard (4.4...8.5).contains(w.seasFeet(open)) else { return nil }
        let p = Place.harborEntrance + Vec.polar(r.uniform(255, 325), r.uniform(9, 15) * Unit.nm), up = p.y - Place.harborEntrance.y, north = up < 0 || up < 5 * Unit.nm && r.chance(0.5)
        guard c.startsCases(p), c.depth(p) > 20, toShore(p) > 9000, Router.route(from: p, to: Place.harborEntrance) != nil else { return nil }
        var t = truth(.ship, at: p, &r, opened: open, since: open, reported: p)
        t.person.isStill = true          // under her own power, not adrift
        var m = More(); m.grave = r.chance(0.75); m.closes = open + r.uniform(48, 100) * 60; m.heading = north ? r.uniform(2, 14) : r.uniform(178, 190)
        if m.grave { t.exhaustion = open + r.uniform(75, 135) * 60; t.death = open + r.uniform(170, 320) * 60 }
        var story = Story(target: .ship, people: 1); story.isLocated = true; story.more = m
        story.known = [Known(position: p, radius: 60, time: open)]
        return (w, t, story, open)
    }

    private static func pier(_ r: inout SeededRandom) -> (Weather, Truth, Story, Double)? {
        let wind = r.uniform(3, 7), from = r.uniform(170, 300), open = minute(r.uniform(5, 5.8) * 3600)
        let w = weather(&r, month: r.pick([5, 6, 6, 7, 8, 9]), visibility: r.pick([0.1, 0.15, 0.25])) { _ in wind } from: { _ in from }
        let light = Place.breakwaterLight, p = light + Vec.polar(r.uniform(215, 325), r.uniform(50, 160))
        guard c.depth(p) > 3, !c.crossesBreakwater(p, p + Vec(-60, 0)) else { return nil }
        let since = open - 60, jacket = r.chance(0.45)
        var t = truth(.person, at: p, &r, opened: open, since: since, reported: light, jacket: jacket, current: 0.5)
        // The others hold on to a floating cooler and go with the water, much as one person does.
        t.kayak = Drifter(.person, current: t.person.current, &r)
        for k in 1...12 { let a = p + t.kayak.displacement(w, since, since + Double(k) * 1800, from: p); if !c.isWater(a) || c.crossesBreakwater(p, a) { return nil } }
        for k in 1...6 { let a = p + t.person.displacement(w, since, since + Double(k) * 1800, from: p); if c.crossesBreakwater(p, a) { return nil } }
        var story = Story(target: .person, people: Int(r.uniform(6, 7.99))), m = More()
        story.sinks = since; story.lostTouch = open; story.seeking = .raft; story.known = [Known(position: light, radius: 380, time: open)]
        m.said = r.chance(0.7) ? story.people - 1 : story.people; m.phoneGone = open + r.uniform(4, 7) * 60
        story.more = m; wearOut(&t, w, from: since, u: r.uniform(0.25, 0.95), jacket: jacket)
        return (w, t, story, open)
    }
    /// How long someone in the water lasts, from the published range for its temperature. The same as in the sinking.
    static func wearOut(_ t: inout Truth, _ w: Weather, from: Double, u: Double, jacket: Bool) {
        let h = Survival.hours(waterC: w.waterC, .street)
        t.exhaustion = from + Survival.sample(h.exhaustion, u) * 3600; t.death = jacket ? from + Survival.sample(h.survival, u) * 3600 : t.exhaustion
    }

    private static func floatie(_ r: inout SeededRandom) -> (Weather, Truth, Story, Double)? {
        let wind = r.uniform(10, 15.5), from = r.uniform(65, 120), open = minute(r.uniform(12, 17) * 3600)
        let w = weather(&r, month: r.pick([6, 7, 7, 8, 8]), visibility: r.pick([10, 8])) { _ in wind } from: { _ in from }
        let y = Place.breakwaterLight.y + r.uniform(1800, 9500), start = Vec(c.shoreX(y) - 90, y), since = open - r.uniform(14, 26) * 60, jacket = r.chance(0.5)
        guard c.isWater(start), w.seasFeet(open) < 3.4 else { return nil }
        var t = truth(.toy, at: start, &r, opened: open, since: since, reported: start, jacket: jacket, current: 0.6)
        let p = start + t.person.displacement(w, since, open, from: start); t.position = p
        for k in 1...14 where !c.isWater(start + t.person.displacement(w, since, since + Double(k) * 1800, from: start)) { return nil }
        guard toShore(p) > 300, c.startsCases(p), Router.route(from: Place.harborEntrance, to: p + Vec(-1500, 0)) != nil else { return nil }
        var story = Story(target: .toy, people: 2), m = More()
        // Sooner or later the waves farther out may tip a light raft.
        if r.chance(0.35) { m.offAt = open + r.uniform(28, 60) * 60 }
        m.swimmer = Drifter(jacket ? .personInJacket : .person, current: t.person.current, &r)
        story.known = [Known(position: p + Vec(r.gaussian(0, 260), r.gaussian(0, 260)), radius: 700, time: open - 240)]
        story.more = m
        return (w, t, story, open)
    }

    private static func fire(_ r: inout SeededRandom) -> (Weather, Truth, Story, Double)? {
        let wind = r.uniform(5, 12), from = r.uniform(180, 340), open = minute(r.uniform(11, 18) * 3600)
        let w = weather(&r, month: r.pick([6, 7, 7, 8, 8, 9]), visibility: r.pick([10, 8])) { _ in wind } from: { _ in from }
        let p = Place.harborEntrance + Vec.polar(r.uniform(230, 345), r.uniform(3.5, 8.5) * Unit.nm)
        guard c.startsCases(p), c.depth(p) > 10, toShore(p) > 2800, w.seasFeet(open) < 3.2, Router.route(from: Place.harborEntrance, to: p) != nil else { return nil }
        var t = truth(.powerboat, at: p, &r, opened: open, since: open, reported: p, jacket: false)
        t.kayak = t.person               // the burning boat, once the people have left it
        for k in 1...8 where !c.isWater(p + t.person.displacement(w, open, open + Double(k) * 1800, from: p)) { return nil }
        var story = Story(target: .powerboat, people: 5), m = More()
        m.spreads = r.chance(0.65); m.smoky = r.chance(0.65); m.jumpAt = open + r.uniform(8, 15) * 60
        m.swimmer = Drifter(.person, current: t.person.current, &r)
        story.isLocated = true; story.more = m; story.known = [Known(position: p, radius: 60, time: open)]
        return (w, t, story, open)
    }

    private static func hoax(_ r: inout SeededRandom) -> (Weather, Truth, Story, Double)? {
        let wind = r.uniform(8, 14), from = r.uniform(180, 340), open = minute(r.uniform(18, 21) * 3600)
        let w = weather(&r, month: r.pick([5, 6, 6, 7, 8, 9]), visibility: r.pick([10, 8, 6])) { _ in wind } from: { _ in from }
        let tower = Place.southTower, light = Place.farLight, way = tower.bearing(to: light), real = r.chance(Tuning.realOdds)
        let p = real ? tower + Vec.polar(way + r.gaussian(0, 0.8), tower.distance(to: light) + r.uniform(3, 8) * Unit.nm) : light + Vec.polar(way, 2.5 * Unit.nm)
        guard c.startsCases(p), c.depth(p) > 8, w.seasFeet(open) < 3.6, Router.route(from: Place.harborEntrance, to: p) != nil else { return nil }
        // Swamped, and just afloat, with the people holding on to it.
        var t = truth(.powerboat, at: p, &r, opened: open, since: open, reported: light, jacket: true)
        for k in 1...14 where !c.isWater(p + t.person.displacement(w, open, open + Double(k) * 1800, from: p)) { return nil }
        if !real { t.fate = .neverLaunched }
        var story = Story(target: .powerboat, people: 2), m = More(); m.isReal = real; story.more = m
        wearOut(&t, w, from: open + 3600, u: r.uniform(0.35, 0.95), jacket: true)
        return (w, t, story, open)
    }

    private static func overboard(_ r: inout SeededRandom) -> (Weather, Truth, Story, Double)? {
        let wind = r.uniform(12, 18), from = r.uniform(200, 320), open = minute(r.uniform(1, 2.6) * 3600)
        let w = weather(&r, month: r.pick([6, 7, 8, 8, 9]), visibility: r.pick([10, 8, 6])) { _ in wind } from: { _ in from }
        guard w.seasFeet(open) < 4.6, w.seasFeet(open + 6 * 3600) < 5.2 else { return nil }
        let path = r.chance(0.5) ? Traffic.southbound : Traffic.northbound, whole = zip(path, path.dropFirst()).reduce(0) { $0 + $1.0.distance(to: $1.1) }
        let knots = r.uniform(11.5, 13.5), at = r.uniform(0.25, 0.95) * whole, seen = open - r.uniform(38, 85) * 60, fell = r.uniform(seen + 120, open - 12 * 60)
        let p = Self.along(path, at - (open - fell) * knots * Unit.knot), jacket = r.chance(0.4), now = Self.along(path, at)
        guard c.startsCases(p), c.contains(now), c.depth(p) > 10, p.distance(to: Place.harborEntrance) < 16 * Unit.nm, Router.route(from: Place.harborEntrance, to: p) != nil else { return nil }
        var t = truth(.person, at: p, &r, opened: open, since: fell, reported: now, jacket: jacket)
        t.position = p + t.person.displacement(w, fell, open, from: p)
        for k in 1...16 where !c.isWater(p + t.person.displacement(w, fell, fell + Double(k) * 1800, from: p)) { return nil }
        wearOut(&t, w, from: fell, u: r.uniform(0.45, 0.98), jacket: jacket)
        guard t.exhaustion > open + 70 * 60 else { return nil }
        var story = Story(target: .person, people: 1), m = More()
        m.track = path; m.along = at; m.knots = knots; m.lastSeen = seen; story.more = m
        return (w, t, story, open)
    }
}

extension Belief {
    /// Guesses for the six newest kinds, again only from what the station has been told.
    static func newer(_ s: GameState, _ story: Story, _ r: inout SeededRandom) -> [Guess] {
        let w = s.weather, n = Tuning.particleCount, m = story.more ?? .init(), sought = s.sought
        var out: [Guess] = []
        func around(_ k: Story.Known) -> Vec { let sd = k.radius / Tuning.ninetyPercent; return k.position + Vec(r.gaussian(0, sd), r.gaussian(0, sd)) }
        func current(_ share: Double = 1) -> Vec { Vec(r.gaussian(0, Tuning.currentResidual), r.gaussian(0, Tuning.currentResidual)) * share }
        func add(_ p: Vec, _ d: Drifter, _ t: Double) { if SeaChart.now.isWater(p) { out.append(Guess(position: p, drifter: d, weight: 1, ashore: false, separated: t)) } }
        let jacket = s.evidence.compactMap { if case .wearsLifeJacket(let j) = $0 { j } else { nil } }.last, body: Leeway = jacket == true ? .personInJacket : .person
        switch s.kind! {
        case .tug, .fire:
            let k = story.known.last!
            for _ in 0..<n { var d = Drifter(m.inWater == nil ? .powerboat : .person, current: current(), &r); if s.kind == .tug { d.isStill = true }; add(around(k), d, k.time) }
        case .pier:
            let k = story.known.last!
            for _ in 0..<n {
                let v = current(0.5), a = Drifter(sought == .raft ? .person : body, current: v, &r)
                if sought == .person, let h = m.heard { add(around(h), a, h.time) }
                else if sought == .person, let f = story.raftSpot {
                    // They went in together, so the group's own drift run backward gives the place.
                    let b = Drifter(.person, current: v, &r); add(f.position - b.displacement(w, story.sinks, f.time, from: f.position) + Vec(r.gaussian(0, 60), r.gaussian(0, 60)), a, story.sinks)
                } else { add(around(k), a, k.time) }
            }
        case .floatie:
            for _ in 0..<n {
                let v = current(0.6)
                if sought == .person, let f = m.toyFound {
                    if let k = story.known.last, k.time > f.time { add(around(k), Drifter(body, current: v, &r), k.time); continue }
                    // They left it somewhere along the way it came.
                    let toy = Drifter(.toy, current: v, &r), seen = story.known.last { $0.time <= f.time }?.time ?? s.opened, off = r.uniform(min(seen, f.time - 60), f.time)
                    add(f.position - toy.displacement(w, off, f.time, from: f.position) + Vec(r.gaussian(0, 60), r.gaussian(0, 60)), Drifter(body, current: v, &r), off)
                } else { let k = story.known.last!; add(around(k), Drifter(.toy, current: v, &r), k.time) }
            }
        case .hoax:
            // Somewhere along the line from the tower, and on the water.
            let lines = s.evidence.compactMap { e -> (Vec, Double, Double)? in if case .bearing(let p, let d, _, let error) = e { (p, d, error) } else { nil } }
            for _ in 0..<n {
                guard let l = lines.first else { break }
                let mean = lines.reduce(0) { $0 + angleDifference($1.1, l.1) } / Double(lines.count)
                let p = l.0 + Vec.polar(l.1 + mean + r.gaussian(0, l.2 / Double(lines.count).squareRoot()), r.uniform(2, 17) * Unit.nm)
                add(p, Drifter(.powerboat, current: current(), &r), s.opened)
            }
        default:
            for _ in 0..<n {
                let v = current()
                if let k = story.known.last { add(around(k), Drifter(body, current: v, &r), k.time); continue }
                // Any time since somebody last saw them, on the line the ship steered.
                let t = r.uniform(story.used.contains("obLast") ? m.lastSeen : s.opened - 2.6 * 3600, s.opened - 8 * 60), wide = story.used.contains("obTrack") ? 110.0 : 800
                add(Story.along(m.track, m.along - (s.opened - t) * m.knots * Unit.knot) + Vec(r.gaussian(0, wide), 0), Drifter(body, current: v, &r), t)
            }
        }
        return out
    }
}
