import Foundation

// The other vessels on the lake: what passes Ludington on an ordinary day, whether or not it ever has a part in the case.
// The station sees only those that send their position on AIS, so many small boats never show.
//
// SOURCE, ships in port: Mason County Press, July 24 and earlier in 2026: a 630-foot self-unloader with stone, a tanker, and tugs with
// tank barges, several in a week. SOURCE, their way along the shore: Lake Carriers' Association and Canadian Marine Conference,
// Recommended Courses (December 2021): southbound 2.2 miles west of Big Sable Point and 2.4 west of Little Sable, northbound 4.2 and 7.0.
// SOURCE, charter fishing: Michigan DNR, Ludington 2013: 1,445 trips, 892 of them in August and none from November to March.
// SOURCE, who must send AIS: 33 CFR 164.46, commercial vessels of 65 feet and over. Charter boats and yachts may.
// SOURCE, who must help: 46 U.S. Code 2304. A master must assist anyone found at sea in danger of being lost, so far as that can be
// done without serious danger to the vessel or the people aboard.
// GUESSES: how often ships pass, speeds, where boats fish, how many of the small ones send AIS, and how often each kind says yes.
// All names are invented.

public struct Passing: Equatable, Sendable {
    public enum Kind: String, Codable, Sendable { case freighter, barge, charter, sail }
    public let id: Int, kind: Kind, name: String, position: Vec, heading: Double, speedKnots: Double, note: String
    public init(id: Int, kind: Kind, name: String, position: Vec, heading: Double, speedKnots: Double, note: String) {
        (self.id, self.kind, self.name, self.position, self.heading, self.speedKnots, self.note) = (id, kind, name, position, heading, speedKnots, note)
    }
    /// In metres, for the chart.
    public var length: Double { switch kind { case .freighter: 192; case .barge: 100; case .charter: 10; case .sail: 11 } }
    public var what: String {
        if id == Traffic.heron { return "Motorboat that picked them up" }
        return switch kind { case .freighter: Coast.now.id == .littlecreek ? "Cargo ship, 630 feet" : "Lake freighter, 630 feet"; case .barge: "Tug pushing a tank barge, 325 feet"; case .charter: "Charter fishing boat, 34 feet"; case .sail: "Sailboat, 36 feet" }
    }
}

/// What the ones that answered are doing. Optional in the save, so older saves still open.
struct TrafficLog: Codable, Equatable {
    struct Help: Codable, Equatable { var id: Int, from: Vec, since: Double, there: Double?, position: Vec, heading = 0.0, saw: Double? }
    var helps: [Help] = [], said: [String] = [], sweeps: [Sweep] = []
    /// When the station's broadcast went out. Added in build 22.
    var heard: Double?
}

struct Traffic {
    struct Vessel { let id: Int, kind: Passing.Kind, name: String, path: [Vec], start: Double, knots: Double, fish: (a: Vec, b: Vec, until: Double)? }
    let all: [Vessel]
    static let heron = 58, sailer = 59        // their numbers on the chart, after every other vessel
    static let voyager = "LAKE VOYAGER", coho = "LUCKY COHO", lady = "THIRD COAST LADY"
    private static let c = SeaChart.ludington
    private static func at(_ lat: Double, _ lon: Double) -> Vec { c.position(latitude: lat, longitude: lon) }
    /// From the edge of the chart to the other. The ends run on, so a ship comes and goes at the edge.
    static let southbound = [at(44.691, -86.331), at(44.0583, -86.5667), at(43.6517, -86.5942), at(43.40, -86.5942)]
    static let northbound = [at(43.40, -86.752), at(43.6517, -86.6995), at(44.0583, -86.6117), at(44.691, -86.3867)]
    private static let inbound = [at(43.40, -86.72), at(43.80, -86.62), at(43.9533, -86.50), Coast.ludington.entrance, Place.basin]
    /// How busy the charter fleet is by month, against August.
    private static let charters = [0, 0, 0, 0.01, 0.03, 0.15, 0.6, 1, 0.3, 0.02, 0, 0]

    init(seed: UInt64, weather w: Weather, opened: Double, kind: CaseKind? = nil) {
        // The courses, harbor and boats below are Ludington's. The other coasts have their own, in OtherTraffic.swift.
        guard Coast.now.id == .ludington else { all = Self.elsewhere(seed: seed, weather: w, opened: opened); return }
        // Dice of its own, so a case is the same whatever passes.
        var r = SeededRandom(seed: seed ^ 0x5452_4146_4649_4321), list: [Vessel] = [], names = ["HURON RANGER", "SUPERIOR CREST", "NORTHERN GRAIN", "LADY OF ESCANABA", "IRON MERIDIAN", "STRAITS PIONEER", "KEWEENAW STAR", "BAY SETTLER"]
        func add(_ k: Passing.Kind, _ n: String, _ p: [Vec], _ t: Double, _ v: Double, _ f: (Vec, Vec, Double)? = nil) { list.append(Vessel(id: list.count, kind: k, name: n, path: p, start: t, knots: v, fish: f.map { ($0.0, $0.1, $0.2) })) }
        let busy = [1, 2, 3].contains(w.month) ? 0.2 : 1.0
        for (way, path) in [Self.southbound, Self.northbound].enumerated() {
            let whole = zip(path, path.dropFirst()).reduce(0) { $0 + $1.0.distance(to: $1.1) }
            // One is on the chart when the case opens, in one direction or the other, unless it is winter. The rest come as they come.
            var t = opened - r.uniform(0.15, 0.85) * whole / (13 * Unit.knot) + (r.chance(0.5) ? 0 : r.uniform(1, 5) * 3600)
            if way == 1, busy == 1, !list.contains(where: { $0.start < opened }) { t = opened - r.uniform(0.2, 0.8) * whole / (13 * Unit.knot) }
            while t < opened + 34 * 3600 {
                if r.chance(busy) { let off = Vec(r.gaussian(0, 350), 0); add(.freighter, names[list.count % names.count], path.map { $0 + off }, t, r.uniform(11.5, 14)) }
                t += r.uniform(4, 10) * 3600
            }
        }
        if r.chance(0.4 * busy) { add(.barge, "TUG ALMA DORAN", Self.inbound, opened + r.uniform(-4, 14) * 3600, 8) }
        // In thick fog the yachts stay in, and so do some of the charter captains. The ones that go out feel their way.
        let fog = w.visibilityNM < Tuning.thickFog
        // Small boats stay in when it is rough, and run for the harbor ahead of it.
        func calm(_ t: Double) -> Bool { w.seasFeet(t) < 3.6 && w.windKnots(t) < 21 }
        func out(_ a: Double, _ b: Double) -> Double? { guard calm(a), a < b else { return nil }; return stride(from: a, to: b, by: 600).first { !calm($0) }.map { $0 - 2700 } ?? b }
        let small = ["REEL PATIENCE", "THIRD COAST LADY", "SPOONFUL", "EARLY BITE"], yachts = ["SLOW WALTZ", "MERIDIAN", "TWO REEFS"]
        for day in 0...1 {
            let midnight = Double(day) * 86400
            for (from, to) in [(5.5, 11.5), (13.0, 19.5)] {
                for i in 0..<Int((Self.charters[w.month - 1] * 4 + r.uniform(0, 0.9)).rounded(.down)) {
                    let y = Place.harborEntrance.y + r.uniform(-9000, 9500), x = Self.c.shoreX(y) - r.uniform(2800, 9500), a = Vec(x, y), b = a + Vec.polar(r.uniform(150, 200), r.uniform(1800, 3600))
                    let start = midnight + (from + r.uniform(0, 1)) * 3600
                    guard Self.c.depth(a) > 10, Self.c.depth(b) > 10, Router.route(from: Place.harborEntrance, to: a) != nil, let until = out(start, midnight + (to - r.uniform(0, 1)) * 3600), until > start + 1800 else { continue }
                    if fog, r.chance(Tuning.charterStaysIn) { continue }
                    add(.charter, i < small.count ? small[i] : small[0], [Place.harborEntrance, a], start, fog ? Tuning.fogCharterKnots : 16, (a, b, until))
                }
            }
            for i in 0..<([5, 6, 7, 8, 9].contains(w.month) ? Int(r.uniform(1, 3.99)) : 0) {
                let start = midnight + r.uniform(7, 13) * 3600, north = r.chance(0.5), off = r.uniform(4500, 13000)
                let path = stride(from: -26000.0, through: 30000, by: 8000).map { d -> Vec in let y = Place.harborEntrance.y + d; return Vec(Self.c.shoreX(y) - off, y) }
                guard path.allSatisfy({ Self.c.depth($0) > 6 }), let until = out(start, midnight + 21 * 3600), until > start + 2 * 3600, !fog else { continue }
                add(.sail, yachts[i], north ? path : path.reversed(), start, r.uniform(4.6, 6.4), nil)
            }
        }
        // The ones that have a voice are the freighter and the two charter boats nearest the harbor when the case opens.
        var vessels = list
        for (k, name) in [(Passing.Kind.freighter, Self.voyager), (.charter, Self.coho)] {
            let near = vessels.indices.filter { vessels[$0].kind == k }.compactMap { i in Self.place(vessels[i], opened + 900).map { (i, $0.position.distance(to: Place.harborEntrance)) } }.min { $0.1 < $1.1 }
            if let i = near?.0 { let v = vessels[i]; vessels[i] = Vessel(id: v.id, kind: v.kind, name: name, path: v.path, start: v.start, knots: v.knots, fish: v.fish) }
        }
        // The next nearest charter boat speaks for herself too. Heather: "why would third coast lady not respond to relay mayday".
        func rename(_ i: Int, _ n: String) { let v = vessels[i]; vessels[i] = Vessel(id: v.id, kind: v.kind, name: n, path: v.path, start: v.start, knots: v.knots, fish: v.fish) }
        if let i = vessels.indices.filter({ vessels[$0].kind == .charter && vessels[$0].name != Self.coho }).compactMap({ i in Self.place(vessels[i], opened + 900).map { (i, $0.position.distance(to: Place.harborEntrance)) } }).min(by: { $0.1 < $1.1 })?.0, vessels[i].name != Self.lady {
            let was = vessels[i].name; for j in vessels.indices where vessels[j].name == Self.lady { rename(j, was) }; rename(i, Self.lady)
        }
        // She may be asked about a sailboat she passed earlier, so in that case she is still on the chart for the first hours.
        if kind == .overdue, !vessels.contains(where: { v in v.name == Self.voyager && [0, 3.0 * 3600].allSatisfy { Self.place(v, opened + $0).map { Self.c.contains($0.position) } ?? false } }) {
            vessels = vessels.map { $0.name == Self.voyager ? Vessel(id: $0.id, kind: $0.kind, name: "LADY OF ESCANABA", path: $0.path, start: $0.start, knots: $0.knots, fish: nil) : $0 }
            let whole = zip(Self.northbound, Self.northbound.dropFirst()).reduce(0) { $0 + $1.0.distance(to: $1.1) }
            vessels.append(Vessel(id: vessels.count, kind: .freighter, name: Self.voyager, path: Self.northbound, start: opened - 0.3 * whole / (13 * Unit.knot), knots: 13, fish: nil))
        }
        all = Self.distinct(vessels)
    }
    /// No two ships with one name are out at the same time. Only the later one is renamed, so nothing else about a case changes.
    static func distinct(_ list: [Vessel]) -> [Vessel] {
        let more = ["PINE RIVER", "AURELIA", "EASTERN LARCH", "ROYAL TERN", "STONE HAVEN", "COPPER RIDGE", "WESTERN ALDER", "NORTHWIND", "SILVER BIRCH", "RED GRANITE", "CALYPSO BAY", "LONG MEADOW"]
        func end(_ v: Vessel) -> Double { v.start + zip(v.path, v.path.dropFirst()).reduce(0) { $0 + $1.0.distance(to: $1.1) } / (v.knots * Unit.knot) }
        var out: [Vessel] = []
        for v in list {
            func isTaken(_ n: String) -> Bool { out.contains { $0.name == n && $0.start < end(v) && end($0) > v.start } || n != v.name && list.contains { $0.name == n } }
            let n = v.kind == .freighter && isTaken(v.name) ? more.first { !isTaken($0) } ?? v.name : v.name
            out.append(Vessel(id: v.id, kind: v.kind, name: n, path: v.path, start: v.start, knots: v.knots, fish: v.fish))
        }
        return out
    }
    /// Where one is by its own plans. Nil before it comes and after it has gone.
    static func place(_ v: Vessel, _ t: Double) -> (position: Vec, heading: Double, knots: Double, note: String)? {
        guard t >= v.start else { return nil }
        if let f = v.fish {
            let out = v.path[0].distance(to: f.a) / (v.knots * Unit.knot), troll = 2.5 * Unit.knot, leg = f.a.distance(to: f.b)
            if t < v.start + out { return (v.path[0] + (f.a - v.path[0]) * ((t - v.start) / out), v.path[0].bearing(to: f.a), v.knots, "Heading out to fish") }
            func fishing(_ t: Double) -> (Vec, Double) {
                let s = max(t - v.start - out, 0) * troll, n = (s / leg).rounded(.down), k = s / leg - n, back = Int(n) % 2 == 1
                return (back ? f.b + (f.a - f.b) * k : f.a + (f.b - f.a) * k, back ? f.b.bearing(to: f.a) : f.a.bearing(to: f.b))
            }
            if t < f.until { let p = fishing(t); return (p.0, p.1, 2.5, "Fishing") }
            let p = fishing(f.until).0, home = p.distance(to: v.path[0]) / (v.knots * Unit.knot)
            return t < f.until + home ? (p + (v.path[0] - p) * ((t - f.until) / home), p.bearing(to: v.path[0]), v.knots, "Heading in") : nil
        }
        var left = (t - v.start) * v.knots * Unit.knot
        for (a, b) in zip(v.path, v.path.dropFirst()) {
            let l = a.distance(to: b); if left <= l { return (a + (b - a) * (left / l), a.bearing(to: b), v.knots, v.kind == .barge && Coast.now.id == .ludington ? "Bound for Ludington" : "Under way") }; left -= l
        }
        return nil
    }
}

extension Game {
    /// What is on the chart now, from the signals they send.
    public var passing: [Passing] { isClosed ? [] : passing(at: state.clock) }
    func passing(at t: Double) -> [Passing] {
        // In these cases the one ship in the channel is the case.
        [sailerPassing, heronPassing].compactMap { $0 } + traffic.all.compactMap { v in
            if v.kind == .freighter, [.crossing, .cruise, .collier].contains(state.kind) { return nil }
            if let h = state.traffic?.helps.first(where: { $0.id == v.id }) {
                return Passing(id: v.id, kind: v.kind, name: v.name, position: h.saw == nil && state.handover == nil ? h.position + Vec.polar(h.heading, (h.there == nil ? helpKnots(v.kind) : 5) * Unit.knot * t.truncatingRemainder(dividingBy: Tuning.tick)) : h.position, heading: h.heading, speedKnots: h.saw != nil ? 0 : h.there == nil ? helpKnots(v.kind) : 5, note: h.there == nil ? "Coming to help" : h.saw != nil ? "Standing by" : "Keeping a lookout")
            }
            guard let p = Traffic.place(v, t), SeaChart.now.contains(p.position) else { return nil }
            let heard = state.traffic?.heard
            // Nobody leaves to go fishing past people in the water.
            if state.kind == .pier, v.kind == .charter, let heard, v.start > heard { return nil }
            let looks = heard.map { t > $0 } == true && p.note != "Heading in" && p.position.distance(to: helpGoal) < Tuning.relayReach
            return Passing(id: v.id, kind: v.kind, name: v.name, position: p.position, heading: p.heading, speedKnots: p.knots, note: looks ? "Keeping a lookout" : p.note)
        }
    }
    private func helpKnots(_ k: Passing.Kind) -> Double { k == .charter ? min(18, isThickFog ? Tuning.fogCharterKnots : 99, smallKnots(seasFeet: state.weather.seasFeet(state.clock))) : 13 }
    private var helpGoal: Vec { datum ?? kayak.position }

    // MARK: Asking them

    /// After a broadcast. The two with a voice answer if they are near enough to matter. The rest hear it and say nothing.
    func trafficHears() {
        guard ![.ice, .disabled, .tug].contains(state.kind), Coast.now.id == .ludington else { return }
        state.traffic = state.traffic ?? TrafficLog(); state.traffic!.heard = state.clock
        // At a fire the closest boat answers and goes, which is told in the case itself. The others keep a lookout.
        guard state.kind != .fire else { return }
        later("ladyAnswer", in: r("ladyWait").uniform(40, 80))
        later("shipAnswer", in: r("shipWait").uniform(50, 110)); later("charterAnswer", in: r("charterWait").uniform(130, 220))
    }
    func trafficEvent(_ tag: String) {
        switch tag {
        case "shipAnswer": answer(Traffic.voyager, "ship")
        case "charterAnswer": answer(Traffic.coho, "charter")
        case "ladyAnswer": answer(Traffic.lady, "lady")
        case "charterAgain":
            guard let v = passing.first(where: { $0.name == Traffic.coho }) else { return }
            if r("charterAgain").chance(0.6) { if eta(v) < Tuning.nearlyThere { say("charterFineNear") } else { say("charterFine", ["eta": Self.longEta(eta(v))]) }; send(v) } else { say("charterStill"); state.traffic!.said.append("still") }
        default: break
        }
    }
    private func eta(_ v: Passing) -> Double { v.position.distance(to: helpGoal) / (helpKnots(v.kind) * Unit.knot) }
    private func answer(_ name: String, _ key: String) {
        guard !isClosed, state.handover == nil, let v = passing.first(where: { $0.name == name }) else { return }
        let goal = helpGoal, far = v.position.distance(to: goal)
        guard far < 16 * Unit.nm, SeaChart.now.contains(goal) else { return }
        let deep = stride(from: 0.0, through: 1, by: 0.05).allSatisfy { SeaChart.now.depth(v.position + (goal - v.position) * $0) > (v.kind == .freighter ? 13 : 2) } && !SeaChart.now.crossesBreakwater(v.position, goal)
        if state.kind == .overdue || state.kind == .hoax {
            // Nobody knows where to send them, so they watch the water they pass.
            say(key + "Watch"); state.traffic!.said.append("watch"); return
        }
        let id: Int, near = eta(v) < Tuning.nearlyThere, roger = key == "ship" ? "rogerVoyager" : key == "lady" ? "rogerLady" : "rogerCoho"
        func come() { ask(near ? say(key + "Near") : say(key + "Coming", ["eta": Self.longEta(eta(v))]), [Reply(label: "Acknowledge", line: roger, effect: .none)]); send(v) }
        if state.kind == .pier {
            // Nobody can see. A loaded ship keeps off the breakwater. A small boat comes at a walk if it can be there in time to matter,
            // and if its captain will take it in among people in the water.
            if key == "ship" { ask(say("shipCant"), [Reply(label: "Acknowledge", line: roger, effect: .none)]) }
            else if deep, eta(v) < Tuning.fogWorthIt, key == "lady" || r("charter").chance(0.5) { come() }
            else { ask(say(key + "Fog"), [Reply(label: "Acknowledge", line: key == "lady" ? roger : "rogerCohoNo", effect: .none)]) }
            return
        }
        if key == "lady" {
            if deep, far < Tuning.relayReach, state.weather.seasFeet(state.clock) <= 4.2 { come() } else { say("ladyWatch") }
            return
        }
        if key == "ship" {
            // A loaded freighter can't follow a search into the shallows.
            if deep, r("ship").chance(0.7) { id = eta(v) < Tuning.nearlyThere ? say("shipNear") : say("shipComing", ["eta": Self.longEta(eta(v))]); send(v) } else { id = say("shipCant") }
            ask(id, [Reply(label: "Acknowledge", line: "rogerVoyager", effect: .none)])
        } else if !deep || state.weather.seasFeet(state.clock) > 4.2 { say("charterRough")
        } else if r("charter").chance(0.5) {
            id = eta(v) < Tuning.nearlyThere ? say("charterNear") : say("charterComing", ["eta": Self.longEta(eta(v))]); send(v)
            ask(id, [Reply(label: "Acknowledge", line: "rogerCoho", effect: .none)])
        } else {
            id = say("charterWont")
            ask(id, [Reply(label: "Remind them of the duty to assist", line: "askCohoAgain", effect: .story, tag: "charterAgain"), Reply(label: "Acknowledge", line: "rogerCohoNo", effect: .none)])
        }
    }
    private func send(_ v: Passing) { state.traffic!.helps.append(.init(id: v.id, from: v.position, since: state.clock, there: nil, position: v.position, heading: v.heading, saw: nil)) }

    // MARK: On the way and on scene

    func moveTraffic(_ dt: Double) {
        guard let log = state.traffic, !log.helps.isEmpty, !isClosed else { return }
        let t = state.clock, w = state.weather
        for i in log.helps.indices {
            guard let v = traffic.all.first(where: { $0.id == log.helps[i].id }) else { continue }
            var h = log.helps[i]; let key = v.kind == .freighter ? "ship" : v.name == Traffic.lady ? "lady" : "charter", round = isThickFog ? 300.0 : 700, goal = h.saw != nil ? h.position : helpGoal, knots = helpKnots(v.kind)
            if h.saw != nil || state.handover != nil || state.isRescued && state.kind?.hasTwoSearches != true { continue }
            if h.there == nil {
                let d = h.position.distance(to: goal), step = knots * Unit.knot * dt
                h.heading = h.position.bearing(to: goal)
                if d <= max(step, 500) { h.there = t; say(key + "There") } else { let n = h.position + (goal - h.position) * (step / d); if SeaChart.now.isClear(from: h.position, to: n) { h.position = n } }
            } else {
                // Slowly round the place where they could be, looking.
                let a = goal.bearing(to: h.position) + 5 * Unit.knot * dt / round * 180 / .pi, n = goal + Vec.polar(a, round), d = h.position.distance(to: n), k = min(5 * Unit.knot * dt / max(d, 1), 1), p = h.position + (n - h.position) * k
                if SeaChart.now.isClear(from: h.position, to: p), SeaChart.now.depth(p) > (v.kind == .freighter ? 11 : 1.5) { h.heading = h.position.bearing(to: p); h.position = p }
            }
            state.traffic!.helps[i] = h
            guard h.there != nil else { continue }
            let run = 5 * Unit.knot * dt
            state.traffic!.sweeps.append(Sweep(time: t, position: h.position, run: run, width: Spotting.sweepWidth(w, t, state.sought, lifeJacket: 0.5), target: state.sought))
            if state.kind == .sinking { takeAboard(i, key, run) } else if state.kind == .pier { hears(i, key, run) } else if (state.kind ?? .kayak).isOneSearch { sees(i, key, run) }
            if isClosed { return }
        }
    }
    /// Off the breakwater in fog. They stay beside whoever they find, and say where.
    private func hears(_ i: Int, _ key: String, _ run: Double) {
        let t = state.clock; guard let hit = spot(from: state.traffic!.helps[i].position, run: run, factor: 1, air: false), !(state.boat.phase == .investigating && state.boat.sighted == hit.target) else { return }
        state.traffic!.helps[i].saw = t
        let p = hit.position + Vec.polar(r("hears\(i)way").uniform(0, 360), r("hears\(i)off").uniform(0, 60))
        state.contacts = contacts + [Contact(boat: key == "lady" ? 10 : 6, time: t, position: p, what: "someone in the water")]
        let id = say(key + "Sees", place(p)), spot = Story.Known(position: p, radius: 90, time: t)
        if story.raftFound == nil { story.known.append(spot); rebuildBelief(); if state.boat.phase == .standingBy { headForKayak() } } else { more.heard = spot; missing(id) }
    }
    private func sees(_ i: Int, _ key: String, _ run: Double) {
        let t = state.clock, v = state.truth, h = state.traffic!.helps[i]
        guard v.fate == .inWater, v.onSurface(t), !SeaChart.now.crossesBreakwater(h.position, v.position) else { return }
        let d = v.position - h.position, odds = Spotting.hazard(distanceSquared: d.x * d.x + d.y * d.y, run: run, sweep: Spotting.sweepWidth(state.weather, t, lifeJacket: v.lifeJacket ? 1 : 0))
        var r = SeededRandom(seed: state.seed ^ 0x4C4F_4F4B &+ UInt64(t) &+ UInt64(h.id) << 32)
        guard odds > 0, r.chance(1 - exp(-odds)) else { return }
        let p = v.position + Vec(r.gaussian(0, 60), r.gaussian(0, 60))
        state.traffic!.helps[i].saw = t
        state.contacts = contacts + [Contact(boat: key == "ship" ? 5 : key == "lady" ? 10 : 6, time: t, position: p, what: "a person in the water")]
        say(key + "Sees", place(p))
        if state.kind != nil { story.known.append(.init(position: p, radius: 150, time: t)); rebuildBelief() } else { learn(.spotted(at: p, radius: 250, time: t)) }
        if state.boat.phase == .standingBy { headForKayak() }
    }
    /// From the boat that went down: a vessel this close brings them aboard itself.
    private func takeAboard(_ i: Int, _ key: String, _ run: Double) {
        let t = state.clock
        guard let hit = spot(from: state.traffic!.helps[i].position, run: run, factor: 1, air: false), !(state.boat.phase == .investigating && state.boat.sighted == hit.target) else { return }
        guard hit.target != .powerboat else { return }        // still afloat, and 29500 is on its way
        state.contacts = contacts + [Contact(boat: key == "ship" ? 5 : key == "lady" ? 10 : 6, time: t, position: hit.position, what: Self.word(hit.target), isPaddler: true)]
        if hit.target == .raft { rescuedRaft(at: hit.position); say(key + "Raft", ["count": String(story.people - 1)]); passedOver(0) }
        else { story.found = t; let alive = state.truth.alive(t); say(key + (alive ? "Person" : "PersonLost")); passedOver(alive ? 0 : 2) }
    }
}

extension Script {
    /// Calls to and from the vessels passing by.
    static let trafficLines: [Line] = [
        Line("shipComing", .freighter, "Station Ludington, this is the motor vessel Lake Voyager. Received your broadcast. Altering course to assist. We should be there in about {eta:longEta}. Over."),
        Line("shipNear", .freighter, "Station Ludington, this is the motor vessel Lake Voyager. Received your broadcast. We're close by. Altering course to assist. Over."),
        Line("shipCant", .freighter, "Station Ludington, this is the motor vessel Lake Voyager. Received your broadcast. We're loaded and can't safely leave deep water. We've posted extra lookouts. Over."),
        Line("shipWatch", .freighter, "Station Ludington, this is the motor vessel Lake Voyager. Received your broadcast. We'll keep a sharp lookout along our track and report any sightings. Over."),
        Line("shipThere", .freighter, "Station Ludington, Lake Voyager. On scene at slow speed, lookouts posted. Over."),
        Line("shipSees", .freighter, "Station Ludington, Lake Voyager. Our lookout has a person in the water. Position {lat:#} north, {lon:#} west. We'll keep them in sight. Over."),
        Line("shipRaft", .freighter, "Station Ludington, Lake Voyager. We have the raft alongside. {count:count} people are coming up the ladder. Over."),
        Line("shipPerson", .freighter, "Station Ludington, Lake Voyager. We have recovered one person from the water. Conscious, signs of hypothermia. Over."),
        Line("shipPersonLost", .freighter, "Station Ludington, Lake Voyager. We have recovered one person from the water. Unresponsive, not breathing. Our crew is doing CPR. Over."),
        Line("charterComing", .charter, "Station Ludington, this is the charter boat Lucky Coho. We heard your broadcast. Bringing our lines in and heading over. Figure about {eta:longEta}. Over."),
        Line("charterNear", .charter, "Station Ludington, this is the charter boat Lucky Coho. We heard your broadcast and we're close by. Heading over now. Over."),
        Line("charterFineNear", .charter, "Station Ludington, Lucky Coho. Understood. We're pulling the lines and heading over. Over."),
        Line("charterWont", .charter, "Station Ludington, this is the charter boat Lucky Coho. We heard you, but I've got a paying party aboard and lines in the water. We're staying where we are. Over."),
        Line("charterRough", .charter, "Station Ludington, this is the charter boat Lucky Coho. We heard your broadcast. I can't take passengers into that. We'll watch from here. Over."),
        Line("charterFine", .charter, "Station Ludington, Lucky Coho. Understood. We're pulling the lines now. About {eta:longEta}. Over."),
        Line("charterStill", .charter, "Station Ludington, Lucky Coho. I have six passengers to think about, and I don't think it's safe for us. We'll keep our eyes open from here. Out."),
        Line("charterWatch", .charter, "Station Ludington, this is the charter boat Lucky Coho. We heard your broadcast. We haven't seen them, but we'll keep looking. Over."),
        Line("charterThere", .charter, "Station Ludington, Lucky Coho. We're here and looking. Nothing yet. Over."),
        Line("charterSees", .charter, "Station Ludington, Lucky Coho! We see somebody in the water! Position {lat:#} north, {lon:#} west. We're staying with them. Over."),
        Line("charterRaft", .charter, "Station Ludington, Lucky Coho. We found the raft. {count:count} people, and we're getting them aboard. Over."),
        Line("charterPerson", .charter, "Station Ludington, Lucky Coho. We pulled one person out of the water. Awake, and very cold. Over."),
        Line("charterPersonLost", .charter, "Station Ludington, Lucky Coho. We pulled one person out of the water. Not breathing. We're doing CPR. Over."),
        // SOURCE for the duty and its limit: 46 U.S. Code 2304, as above. The words are GUESSES.
        Line("charterFog", .charter, "Station Ludington, this is the charter boat Lucky Coho. We heard you. I've got passengers aboard, and I can't see past the bow. We're stopped and listening. We'll call if we hear anybody. Over."),
        Line("ladyComing", .lady, "Station Ludington, this is the charter boat Third Coast Lady. We copied your broadcast. We're coming to help, about {eta:longEta}. Over."),
        Line("ladyNear", .lady, "Station Ludington, this is the charter boat Third Coast Lady. We copied your broadcast, and we're close by. We're coming in slow, with everyone on lookout. Over."),
        Line("ladyWatch", .lady, "Station Ludington, this is the charter boat Third Coast Lady. We copied your broadcast. We can't get there in time to help, but everybody aboard is watching the water. Over."),
        Line("ladyFog", .lady, "Station Ludington, this is the charter boat Third Coast Lady. We copied your broadcast. We're too far off to get there in time in this fog. We've stopped to listen, and we'll call if we hear anyone. Over."),
        Line("ladyThere", .lady, "Station Ludington, Third Coast Lady. We're on scene and going slow. Nothing yet. Over."),
        Line("ladySees", .lady, "Station Ludington, Third Coast Lady! We've got somebody in the water! Position {lat:#} north, {lon:#} west. We're staying right here with them. Over."),
        Line("ladyRaft", .lady, "Station Ludington, Third Coast Lady. We found the raft. {count:count} people, and we're helping them aboard. Over."),
        Line("ladyPerson", .lady, "Station Ludington, Third Coast Lady. We have one person out of the water. Awake, and shivering hard. Over."),
        Line("ladyPersonLost", .lady, "Station Ludington, Third Coast Lady. We have one person out of the water. They're not breathing. We've started CPR. Over."),
        Line("rogerLady", .station, "Third Coast Lady, Station Ludington, roger, thank you. Report any sightings. Over."),
        Line("rogerVoyager", .station, "Lake Voyager, Station Ludington, roger, thank you. Report any sightings. Over."),
        Line("rogerCoho", .station, "Lucky Coho, Station Ludington, roger, thank you. Report any sightings. Over."),
        Line("rogerCohoNo", .station, "Lucky Coho, Station Ludington, roger. Out."),
        Line("askCohoAgain", .station, "Lucky Coho, Station Ludington. There may be a person in danger. A master must assist if it can be done without serious danger to the vessel or the people aboard. Can you assist safely? Over."),
    ]
}
