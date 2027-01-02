import Foundation

/// A boat that belongs to someone else: the county sheriff's Marine Patrol, or the city's Harbor One. The station can ask for help
/// but gives no orders. Each crew decides whether to come, how to search, and when to go home.
public struct Patrol: Codable, Equatable, Sendable {
    public enum Owner: Int, Codable, CaseIterable, Sendable {
        case sheriff, city
        public var name: String { self == .sheriff ? "MARINE PATROL" : Script.shown("HARBOR ONE") }
        /// How the radio lines for this boat begin.
        var line: String { self == .sheriff ? "patrol" : "harbor" }
        var dock: Vec { Coast.now.id != .ludington ? Place.dock : self == .sheriff ? Harbor.patrolDock : Harbor.marina }
        var place: WritableKeyPath<GameState, Patrol?> { self == .sheriff ? \.patrol : \.harborOne }
    }
    public let owner: Owner
    public enum Phase: String, Codable, Sendable { case asked, preparing, transit, searching, recovering, returning, home, noCrew, tooRough }
    public internal(set) var phase: Phase = .asked
    public internal(set) var position = Place.harborEntrance, heading = 270.0, speedKnots = 0.0
    var until = 0.0, route: [Vec] = [], path: [Vec] = [], leg = 0
    /// What the station asked for. With no answer they search near the beach, where they know the water.
    var nearKayak = false
    /// The same in plain words, and later ones too. Added after build 23.
    var area: Area?
    /// How many points of the path come before the water they search. Nil once they are there. Added after build 23.
    var outbound: Int?
    var isOnTheWay: Bool { [.transit, .searching].contains(phase) && outbound != nil }
    /// The boat has been out on other work, so the tank is not full.
    var gallons = 0.0
    /// Set once they have said their time is short. Older saves have no value.
    var saidLow: Bool?
    var sweeps: [Sweep] = []
    init(_ o: Owner) { owner = o }
    public var isOut: Bool { [.transit, .searching, .recovering, .returning].contains(phase) }
    public var fuelLeft: Double { gallons / Tuning.patrolGallons }
}

extension Game {
    /// The other boats that are out helping.
    public var helpers: [Patrol] { [state.patrol, state.harborOne].compactMap { $0 }.filter(\.isOut) }
    /// The other boats still getting ready, and the seconds until each leaves the harbor. Their crews gave the time by radio.
    public var helperCountdowns: [(owner: Patrol.Owner, seconds: Double)] {
        [state.patrol, state.harborOne].compactMap { $0 }.filter { $0.phase == .preparing }.map { ($0.owner, max(0, $0.until - state.clock)) }
    }
    private func isRough(_ o: Patrol.Owner) -> Bool {
        state.weather.seasFeet(state.clock) > (o == .city ? Tuning.harborSeaLimitFeet : Tuning.patrolSeaLimitFeet) || state.weather.windKnots(state.clock) > Tuning.stormKnots || fogKeepsIn(o)
    }

    func patrolAvailable(_ o: Patrol.Owner) -> (allowed: Bool, note: String) {
        guard let p = state[keyPath: o.place] else { return (true, o == .city ? state.kind == .pier ? "The city's boat. The light is close by, but the captain decides about the fog." : "The city's boat. It stays near the harbor." : "The sheriff's boat. You can ask, but they decide.") }
        switch p.phase {
        case .asked, .preparing: return (false, p.phase == .asked ? "Waiting for their answer." : "They leave the harbor at about \(Clock.text(p.until)).")
        // One question at a time: they answer, and then the station says whether to carry on.
        case .transit, .searching where state.queue.contains { $0.event == .patrolStatus && $0.value == o.rawValue }: return (false, "Asked. Waiting for their answer.")
        case .transit, .searching: return (true, areas(o).count > 1 ? "Ask how it's going, or send them somewhere else." : "Ask how their search is going.")
        case .recovering: return (false, state.kind == .pier ? "They have people aboard." : "They have the \((state.kind ?? .kayak).person).")
        case .returning, .home: return (false, "They have gone in for fuel.")
        case .noCrew: return (false, "They have no crew available.")
        case .tooRough: return isRough(o) ? (false, fogKeepsIn(o) ? "They won't run in this fog." : "Too rough for their boat.") : (true, "It has eased. You can ask again.")
        }
    }
    func callPatrol(_ o: Patrol.Owner) {
        if let p = state[keyPath: o.place], p.isOut { say(o.line + "AskStatus"); schedule(.patrolStatus, in: 6, o.rawValue); return }
        state[keyPath: o.place] = Patrol(o); say(o.line + "Ask"); schedule(.patrolAnswer, in: 8, o.rawValue)
    }
    func handlePatrol(_ e: Scheduled.Event, _ value: Int) {
        guard let o = Patrol.Owner(rawValue: value), var p = state[keyPath: o.place] else { return }
        if e == .patrolStatus {
            if [.transit, .searching].contains(p.phase) { askArea(o, say(o.line + (p.isOnTheWay ? "Way" : "Status"))) } else if p.phase == .returning { say(o.line + "In") }
            return
        }
        // Its own dice, so asking never changes what else happens in the case. The first case always has a crew, to meet them.
        var r = SeededRandom(seed: (state.seed ^ 0x5041_5452_4f4c) &+ UInt64(value) &* 104_729)
        let free = r.chance(Tuning.patrolFree(month: state.weather.month, dark: state.weather.isDark(state.clock))) && !(o == .city && Coast.now.id == .marquette && state.weather.isDark(state.clock)) || state.isFirst
        if !free { state[keyPath: o.place]!.phase = .noCrew; say(o.line + "No"); return }
        if isRough(o) { state[keyPath: o.place]!.phase = .tooRough; say(fogKeepsIn(o) ? "harborFog" : o.line + "Rough"); return }
        p.phase = .preparing; p.until = state.clock + Tuning.patrolMinutes * 60; p.gallons = Tuning.patrolGallons * r.uniform(0.5, 0.85)
        state[keyPath: o.place] = p
        if o == .city { say("harborYes"); return }
        // Off the light there is only one place to look.
        if state.kind == .pier { state[keyPath: o.place]!.nearKayak = true; say("patrolYes"); return }
        ask(say("patrolYes"), [Reply(label: "Close to the beach", line: "patrolBeach", effect: .beach), Reply(label: "Around the \(sceneName)", line: "patrolKayak", effect: .kayakArea)] + moreAreas(.sheriff))
    }

    /// Where the patrol looks: two lanes along the beach, or a square around where the kayak was found. Harbor One
    /// keeps to the beaches beside the harbor. Only water deep enough for it.
    func patrolPath(nearKayak: Bool, _ o: Patrol.Owner = .sheriff) -> [Vec] { patrolPath(nearKayak ? .scene : .shore, o) }
    func patrolPath(_ area: Patrol.Area, _ o: Patrol.Owner, from: Vec? = nil) -> [Vec] { patrolWay(area, o, from: from).path }
    /// The path, and how much of it is the way out to where the search begins.
    func patrolWay(_ area: Patrol.Area, _ o: Patrol.Owner, from: Vec? = nil) -> (path: [Vec], outbound: Int?) {
        let c = SeaChart.now, isStraight = Coast.now.id == .ludington
        var want: [Vec] = []
        if state.kind == .pier {
            // The sheriff's boat starts where they should have drifted to by now. The city's starts at the light, where they went in.
            let p = SearchPlan(kind: .expandingSquare, center: .zero, reference: state.clock, heading: driftHeading, spacing: max(sweepWidth(at: state.clock), 120), width: 0.8 * Unit.nm)
            want = p.path.map { (o == .sheriff ? datum ?? kayak.position : kayak.position) + $0 }
        } else if area == .breakwater {
            want = breakwaterPath()
        } else if area == .scene {
            let gap = max(Spotting.sweepWidth(state.weather, state.clock, lifeJacket: 0.5), 0.1 * Unit.nm)
            want = SearchPlan(kind: .expandingSquare, center: .zero, reference: state.clock, heading: driftHeading, spacing: gap, width: 2 * Unit.nm).path.map { kayak.position + $0 }
        } else {
            let middle = o == .city ? Place.harborEntrance : datum ?? kayak.position, half = o == .city ? 4 : 6      // each step is 700 m
            if !isStraight { for (off, isBack) in [(350.0, false), (800, true)] { let l = lane(beside: middle, off, half); want += isBack ? l.reversed() : l } }
            for (offshore, way) in [(350.0, 1.0), (800, -1)] where isStraight {
                for k in -half...half {
                    var q = Vec(middle.x, middle.y + Double(k) * way * 700)
                    while c.isWater(q), q.x < middle.x + 40_000 { q.x += 50 }
                    want.append(q - Vec(offshore, 0))
                }
            }
        }
        var path: [Vec] = [], outbound: Int?
        for q in want where c.depth(q) >= 1.5 { if let last = path.last ?? Optional(from ?? o.dock), let r = Router.route(from: last, to: q) { path += r; outbound = outbound ?? path.count } }
        return (path, outbound)
    }

    /// Points 700 m apart that follow a bending shore, this far off it.
    private func lane(beside p: Vec, _ off: Double, _ half: Int) -> [Vec] {
        let c = SeaChart.now
        func settle(_ q: Vec) -> Vec { var q = q; for _ in 0..<12 { q += Vec.polar(c.offshore(q), min(max(off - c.toLand(q), -1500), 1500)) }; return q }
        func walk(_ side: Double) -> [Vec] {
            var q = settle(p), out: [Vec] = []
            for _ in 0..<half { for _ in 0..<7 { q = q + Vec.polar(c.offshore(q) + side, 100); q += Vec.polar(c.offshore(q), min(max(off - c.toLand(q), -100), 100)) }; out.append(q) }
            return out
        }
        return walk(-90).reversed() + [settle(p)] + walk(90)
    }

    func movePatrol(_ dt: Double, _ o: Patrol.Owner) {
        let place = o.place
        guard var p = state[keyPath: place] else { return }
        let t = state.clock, seas = state.weather.seasFeet(t)
        let fast = smallKnots(seasFeet: seas), slow = searchKnots(seasFeet: seas)
        switch p.phase {
        case .asked, .home, .noCrew, .tooRough: return
        case .preparing:
            guard t >= p.until else { return }
            (p.path, p.outbound) = patrolWay(p.where_, o); p.leg = 0; p.position = o.dock
            p.phase = p.path.isEmpty ? .home : .transit
            state[keyPath: place] = p
            guard o == .sheriff else { return }
            // The question about where to look is closed once they leave.
            takeBack { $0.replies.contains { $0.effect == .beach } }
            if p.phase == .transit { say("patrolOut") }
            return
        case .recovering:
            if state.kind == .pier {        // somebody else may still be out there, so the case goes on while they run in
                if t >= p.until { state[keyPath: place]!.route = Router.route(from: p.position, to: o.dock) ?? [o.dock]; state[keyPath: place]!.phase = .returning }
                return
            }
            if state.handover == nil, t >= p.until { let v = state.truth; close(v.alive(p.until) ? (v.exhaustion > t ? .foundWell : .foundPoor) : .foundDeceased) }
            return
        case .transit, .searching, .returning: break
        }
        p.speedKnots = p.phase == .searching ? slow : fast
        p.gallons -= dt / 3600 * Tuning.patrolGallonsPerHour(p.speedKnots)
        if Harbor.contains(p.position) { p.speedKnots = Harbor.speed(p.speedKnots * Unit.knot, at: p.position, goingIn: p.phase == .returning) / Unit.knot }
        var left = p.speedKnots * Unit.knot * dt; let run = left
        while left > 0 {
            let goal: Vec
            if p.phase == .returning {
                guard let next = p.route.first else { p.phase = isRough(o) ? .tooRough : .home; p.speedKnots = 0; break }
                goal = next
            } else { goal = p.path[p.leg] }
            let d = p.position.distance(to: goal)
            if d > 1 { p.heading = p.position.bearing(to: goal) }
            if d > left { p.position += (goal - p.position) * (left / d); break }
            p.position = goal; left -= d
            note(o == .sheriff ? 1 : 2, true, goal, p.heading, at: t - left / (p.speedKnots * Unit.knot))
            if p.phase == .returning { p.route.removeFirst(); continue }
            p.phase = .searching; p.leg += 1; if let n = p.outbound, p.leg >= n { p.outbound = nil }
            if p.leg >= p.path.count { p.path.reverse(); p.leg = min(1, p.path.count - 1); if p.path.count < 2 { break } }     // back the way they came
        }
        state[keyPath: place] = p
        guard [.transit, .searching].contains(p.phase) else { return }
        lookFromPatrol(run, place)
        guard state[keyPath: place]!.phase != .recovering else { return }
        let way = Router.route(from: p.position, to: o.dock) ?? [o.dock]
        let need = Router.time(from: p.position, way, speed: fast * Unit.knot) / 3600 * Tuning.patrolGallonsPerHour(fast)
        let spare = p.gallons - need - Tuning.patrolGallons * Tuning.fuelReserve
        if isRough(o) || spare < 0 {
            state[keyPath: place]!.phase = .returning; state[keyPath: place]!.route = way; say(o.line + (isRough(o) ? "Rough" : "Home"))
        } else if p.phase == .searching, p.saidLow != true, spare / Tuning.patrolGallonsPerHour(slow) * 60 < Tuning.lowWarningMinutes {
            state[keyPath: place]!.saidLow = true; say(o.line + "Low")       // at once, if they came out with less than that
        }
    }
    /// The same spotting curve as the station's own boat, with fewer eyes aboard.
    private func lookFromPatrol(_ run: Double, _ place: WritableKeyPath<GameState, Patrol?>) {
        let t = state.clock, w = state.weather, p = state[keyPath: place]!, factor = Tuning.patrolLookout * (p.phase == .transit ? 0.4 : 1), v = state.truth
        if state.kind == .pier { lookInFog(run, place, factor); return }
        let known = state.evidence.compactMap { if case .wearsLifeJacket(let j) = $0 { j ? 1.0 : 0.0 } else { nil } }.last ?? 0.5
        state[keyPath: place]!.sweeps.append(Sweep(time: t, position: p.position, run: run, width: Spotting.sweepWidth(w, t, lifeJacket: known) * factor))
        // Once the station's boat is closing on someone, it makes the rescue.
        guard v.onSurface(t), !state.isRescued, state.boat.phase != .investigating else { return }
        if isBay, !bayLookedFor.contains(.person) || bayLookedFor.contains(.rocks) { return }
        let d = v.position - p.position
        let h = Spotting.hazard(distanceSquared: d.x * d.x + d.y * d.y, run: run, sweep: Spotting.sweepWidth(w, t, state.kind == .floatie && !more.isOff ? .toy : .person, lifeJacket: v.lifeJacket ? 1 : 0) * factor)
        guard h > 0, state.random.chance(1 - exp(-h)) else { return }
        state[keyPath: place]!.phase = .recovering; state[keyPath: place]!.until = t + 5 * 60; state[keyPath: place]!.position = v.position; state[keyPath: place]!.speedKnots = 0
        state.contacts = contacts + [Contact(boat: p.owner == .sheriff ? 1 : 2, time: t, position: v.position, what: "the \((state.kind ?? .kayak).person)", isPaddler: true)]
        let how = !v.alive(t) ? 2 : v.exhaustion > t ? 0 : 1
        let id = p.owner == .city ? say("harborFound", ["how": Script.list("how")[how]]) : say(["patrolWell", "patrolPoor", "patrolLost"][how])
        begin(p.owner == .sheriff ? 1 : 2, how, call: id)
    }
    /// Off the breakwater there are two to find, the group on the cooler and the deckhand, and the boat brings in whoever it reaches.
    private func lookInFog(_ run: Double, _ place: WritableKeyPath<GameState, Patrol?>, _ factor: Double) {
        let t = state.clock, p = state[keyPath: place]!
        state[keyPath: place]!.sweeps.append(Sweep(time: t, position: p.position, run: run, width: Spotting.sweepWidth(state.weather, t, state.sought, lifeJacket: 0.5) * factor, target: state.sought))
        guard let hit = spot(from: p.position, run: run, factor: factor, air: false), !(state.boat.phase == .investigating && state.boat.sighted == hit.target) else { return }
        let isGroup = hit.target == .raft
        state[keyPath: place]!.phase = .recovering; state[keyPath: place]!.until = t + (isGroup ? 10 : 5) * 60; state[keyPath: place]!.position = hit.position; state[keyPath: place]!.speedKnots = 0
        state.contacts = contacts + [Contact(boat: p.owner == .sheriff ? 1 : 2, time: t, position: hit.position, what: called(hit.target), isPaddler: true)]
        if isGroup { groupFound(byBoat: true, p.owner == .sheriff ? "Patrol" : "Harbor"); return }
        let how = !state.truth.alive(t) ? 2 : state.truth.exhaustion > t ? 0 : 1
        story.found = t; more.countKnown = true
        if p.owner == .city { say("harborFound", ["how": Script.list("how")[how]]) } else { say(["patrolWell", "patrolPoor", "patrolLost"][how]) }
        passedOver(how)
    }
}
