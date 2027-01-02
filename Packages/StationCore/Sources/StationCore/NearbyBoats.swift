import Foundation

// Boats from the next stations along the shore. Heather: "Boat returned for crew hours limit. Is that a real thing? Can other nearby stations
// send boats to aid search?" Both are. The sources are in docs/SOURCES.md under "Boats from nearby stations".
//
// SOURCE that they come: in May 2014 Station Ludington's boat and a helicopter began a search, and boat crews from Station Muskegon joined it
// (marinelink.com, searching-michigan368965). Sector sends them; the player asks Sector. That the player then says how each is used, to Sector at
// first and to the boat itself later, is a simplification: the on-scene coordinator or Sector would.

/// A boat from another station.
public struct Neighbor: Codable, Equatable, Sendable {
    public enum Home: Int, Codable, CaseIterable, Sendable {
        case manistee, muskegon
        /// The station's own second boat and second aircraft, where it has them. See `SecondCrews.swift`. Added with the order book.
        case boat2, air2
        /// A long-range search plane, which Sector asks another air station for. See `Hercules.swift`. Added in build 26.
        case plane
        /// Which kind of boat it has. SOURCES: Station Manistee's fact sheet lists motor lifeboat 47284; Station Muskegon is manned from Station
        /// Grand Haven, which has two 45-foot response boats. No number was found for those, so that one goes by its station's name.
        /// The ones from other stations.
        static let away: [Home] = [.manistee, .muskegon]
        /// A crew with an order of its own, apart from the boats that Sector sends from the next stations.
        var isOurs: Bool { self == .boat2 || self == .air2 || self == .plane }
        var isAircraft: Bool { self == .air2 || self == .plane }
        var kind: Asset.Kind { switch self { case .manistee: .lifeboat47; case .muskegon: .response45; case .boat2: .secondBoat; case .air2: .secondAircraft; case .plane: .searchPlane } }
        var speaker: Speaker { switch self { case .manistee: .manisteeBoat; case .muskegon: .muskegonBoat; case .boat2: .boat2; case .air2: .aircraft2; case .plane: .searchPlane } }
        /// How its radio lines begin.
        var line: String { switch self { case .manistee: "manistee"; case .muskegon: "muskegon"; case .boat2: "boat2"; case .air2: "air2"; case .plane: "plane" } }
        /// Manistee's harbor entrance is on the rules' chart. Muskegon is south of it.
        var dock: Vec { switch self { case .manistee: Coast.ludington.landings[2]; case .muskegon: Tuning.muskegon; case .boat2: Place.dock; case .air2: Tuning.heloHome; case .plane: Tuning.planeHome } }
        public var station: String { switch self { case .manistee: "Station Manistee"; case .muskegon: "Station Muskegon"; case .boat2: "the station"; case .air2: StationSheet.here.asset(.aircraft2)?.home ?? "the air station"; case .plane: "Air Station Elizabeth City" } }
        public var name: String { switch self { case .manistee: "47284"; case .muskegon: "MUSKEGON BOAT"; case .boat2: StationSheet.here.asset(.boat2)?.name ?? "BOAT 2"; case .air2: (StationSheet.here.asset(.aircraft2)?.name ?? "AIRCRAFT 2").uppercased(); case .plane: "RESCUE 2017" } }
        /// In the middle of a sentence.
        public var short: String { switch self { case .manistee: "47284"; case .muskegon: "the Muskegon boat"; default: name } }
        /// In `Contact` and `Handover`.
        var contact: Int { 11 + rawValue }
        var carrier: Int { 3 + rawValue }
    }
    public enum Phase: String, Codable, Sendable { case preparing, transit, searching, standingBy, closing, alongside, recovering, towing, returning, home, noBoat }
    public let home: Home
    public internal(set) var phase = Phase.preparing, position: Vec, heading = 270.0, speedKnots = 0.0
    /// It comes to take over from 29500, not to search beside it.
    public internal(set) var relieves = false
    public internal(set) var plan: SearchPlan?
    var until: Double, route: [Vec] = [], leg = 0
    /// Where in the pattern it starts, when it takes over one that is under way.
    var offset: Vec?
    /// Gallons burned, and seconds since it left its dock.
    var gallons = 0.0, out = 0.0
    /// How many areas it has finished, and whether it has named the one it is going to.
    var searches = 0, told = false, saidLow = false
    /// Whether it has looked again at where to search, now that it is nearly there, and what it is closing on.
    var hasLookedAgain = false, sighted: Target?
    /// On a pattern that the player gave it. Added after build 23.
    var isOrdered: Bool?
    /// What only the search plane needs. See `Hercules.swift`.
    var radar: Radar?
    var sweeps: [Sweep] = [], trail: [Vec] = []
    init(_ h: Home, until: Double) { home = h; position = h.dock; self.until = until }
    public var isOut: Bool { ![.preparing, .home, .noBoat].contains(phase) }
    /// Free to be told where to search.
    var isFree: Bool { [.transit, .searching, .standingBy].contains(phase) }
    public var wasSent: Bool { phase != .noBoat }
}

extension Tuning {
    // MARK: Boats from nearby stations
    /// SOURCE: search units are ready to leave within 30 minutes (B-0). From Sector's call to leaving the dock: GUESSES inside that.
    static let neighborReady = 14.0...26.0
    /// GUESSES. Station Manistee always has a crew on, for a larger area. Station Muskegon is manned "as able".
    static func neighborFree(_ h: Neighbor.Home) -> Double { h == .manistee ? 0.9 : 0.7 }
    /// Hours a crew may be under way in a day on a boat of 40 feet or more: 10, 8 in seas over 4 feet, 6 in heavy weather.
    /// SOURCE: BOAT Manual volume I, table 4-2, as two sets of crew study cards give it (docs/SOURCES.md). That heavy weather begins at 8 feet is a GUESS here.
    static func bigCrewHours(seasFeet s: Double) -> Double { s < 4 ? 10 : s < 8 ? 8 : 6 }
    /// SOURCES, 47-foot motor lifeboat: 394 gallons, of which 373 can be used; 20 to 22 knots cruising and 25 at most; 200 miles at cruising speed.
    /// The 45-foot boat has the numbers it has at the other stations. The speeds in a sea are GUESSES: the lifeboat is slower in a calm and loses less in waves.
    static func neighborKnots(_ h: Neighbor.Home, seasFeet s: Double) -> Double {
        if h == .air2 { return heloKnots }
        if h == .plane { return planeKnots }
        if h == .boat2 { return secondIsBig ? bigKnots(seasFeet: s) : smallKnots(seasFeet: s) }
        return h == .manistee ? (s < 3 ? 22 : s < 4 ? 20 : s < 5 ? 18 : s < 6 ? 15 : s < 8 ? 12 : 9) : bigKnots(seasFeet: s)
    }
    static func neighborGallons(_ h: Neighbor.Home) -> Double { switch h { case .manistee: 373; case .muskegon: 495; case .boat2: secondIsBig ? 495 : 105; case .air2: heloHours / (1 - fuelReserve); case .plane: planeHours } }
    /// 41 gallons an hour at 22 knots follows from the range. The others are GUESSES around it.
    static func neighborGallonsPerHour(_ h: Neighbor.Home, _ knots: Double) -> Double { h == .manistee ? gallons(knots, [(0, 4), (8, 11), (12, 20), (22, 41), (25, 52)]) : h == .air2 ? 1 : h == .plane ? (knots > planeSearchKnots ? 1 : planeLowBurn) : h == .boat2 && !secondIsBig ? patrolGallonsPerHour(knots) : bigGallonsPerHour(knots) }
    /// SOURCE: BOAT Manual volume I, table 3-2: 20 feet and 50 knots for a heavy weather crew, which a lifeboat station has. The 45-foot boat as at the other stations.
    static func neighborLimits(_ h: Neighbor.Home) -> (seas: Double, wind: Double) { h == .manistee ? (20, 50) : h == .air2 ? (99, 50) : h == .plane ? (99, planeWindLimit) : h == .boat2 && !secondIsBig ? (10, 40) : (12, 45) }
    /// GUESSES: bringing people aboard, and how long before a boat with nowhere left to search looks again.
    static let neighborAlongside = 5.0 * 60, neighborWaits = 10.0 * 60
    /// GUESS. A boat farther off than this leaves its water to whoever is there sooner, and picks its own area once it is this near.
    static let neighborNear = 12.0 * 60
}

extension Game {
    public var neighbors: [Neighbor] { state.neighbors ?? [] }
    /// The cases that last long enough for a boat an hour or more away. Off the breakwater it is over in minutes, and tows, fires and the ice have their own help.
    var hasNeighbors: Bool { !isOff(.nearby) && state.edition != .kayak }
    /// There is still somebody to find or to fetch, and nobody has them yet.
    var needsNeighbors: Bool { !isClosed && state.handover == nil && isLooking && !airHasThem }

    // MARK: Asking for one

    /// The boat that would be sent next, or nil when both have been asked for.
    private var nextHome: Neighbor.Home? { Neighbor.Home.allCases.filter { h in !h.isOurs && !neighbors.contains { $0.home == h } }.min { arrival($0) < arrival($1) } }
    /// Seconds under way from a station to the middle of the likely area.
    private func arrival(_ h: Neighbor.Home) -> Double { let to = datum ?? kayak.position; return Router.time(from: h.dock, way(h, h.dock, to), speed: knots(h) * Unit.knot) }
    func way(_ h: Neighbor.Home, _ a: Vec, _ b: Vec) -> [Vec] { h.isAircraft ? [b] : lakeWay(a, b) }
    /// Knots while searching.
    func pace(_ h: Neighbor.Home) -> Double { h == .plane ? Tuning.planeSearchKnots : h.isAircraft ? Tuning.heloSearchKnots : searchKnots(seasFeet: state.weather.seasFeet(state.clock)) }
    /// Muskegon is off the rules' chart, so the way there or from there goes by Little Sable Point.
    func lakeWay(_ a: Vec, _ b: Vec) -> [Vec] {
        if !SeaChart.now.contains(b) { let p = Self.littleSable; return (Router.route(from: a, to: p) ?? [p]) + [b] }
        return Coast.now.id == .ludington ? towWay(a, b) : Router.route(from: a, to: b) ?? [b]
    }
    func knots(_ h: Neighbor.Home) -> Double { min(Tuning.neighborKnots(h, seasFeet: state.weather.seasFeet(state.clock)), isThickFog && !h.isAircraft ? Tuning.fogTransitKnots : .greatestFiniteMagnitude) }

    func nearbyAvailable() -> (allowed: Bool, note: String) {
        guard hasNeighbors else { return (false, "Not for this case.") }
        guard needsNeighbors else { return (false, "Nobody is missing any more.") }
        if state.queue.contains(where: { $0.tag == "nearbyAnswer" }) { return (false, "Asked. Waiting for an answer.") }
        guard nextHome != nil else {
            return (false, !neighbors.contains { $0.wasSent && !$0.home.isOurs } ? "No other station has a boat free." : neighbors.contains { !$0.home.isOurs && ($0.phase == .preparing || $0.isOut) } ? "No other station can send one." : "They have gone home.")
        }
        if neighbors.contains(where: { $0.wasSent && !$0.home.isOurs }) { return (true, "The next nearest station. Sector decides.") }
        let b = state.boat
        if b.isOut, crewHoursLeft < 4 { return (true, "29500's crew has \(crewHoursLeft < 1.5 ? "about an hour" : "about \(Int(crewHoursLeft.rounded())) hours") left. A relief takes an hour or more to get here.") }
        return (true, "From Manistee or Muskegon. It takes an hour or more.")
    }
    func askNearby() { say("askNearby"); later("nearbyAnswer", in: answerTime() + 3) }
    /// Sector finds a boat, or says that there is none. Its own dice, so asking never changes what else happens in the case.
    private func nearbyAnswer() {
        guard needsNeighbors, let h = nextHome else { return }
        let t = state.clock, d = r("nearby\(h.line)"), rough = isTooRough(h)
        if rough || !d.chance(Tuning.neighborFree(h)) {
            var n = Neighbor(h, until: t); n.phase = .noBoat; state.neighbors = neighbors + [n]
            say("nearbyNo", ["station": Script.list("nearbyStation")[h.rawValue]])
            if nextHome != nil { later("nearbyAnswer", in: afterLast() + 4) }
            return
        }
        let ready = r("nearby\(h.line)ready").uniform(Tuning.neighborReady.lowerBound, Tuning.neighborReady.upperBound) * 60
        state.neighbors = neighbors + [Neighbor(h, until: t + ready)]
        let id = say("nearbyYes", ["station": Script.list("nearbyStation")[h.rawValue], "boat": Script.list("nearbyBoat")[h.rawValue], "eta": Self.longEta(ready + arrival(h))])
        // With 29500 in its dock and nothing left undone there is nothing to take over.
        let beside = Reply(label: "Search an area of their own", line: "nearbyBeside", effect: .story, tag: "nearbyBeside")
        ask(id, [beside] + (canRelieve ? [Reply(label: state.boat.isOut ? "Take over from 29500" : "Take up the search 29500 left", line: "nearbyRelieve", effect: .story, tag: "nearbyRelieve")] : []))
    }
    func isTooRough(_ h: Neighbor.Home) -> Bool { let l = Tuning.neighborLimits(h), t = state.clock; return state.weather.seasFeet(t) > l.seas || state.weather.windKnots(t) > l.wind }
    private var canRelieve: Bool { state.boat.isOut && state.boat.phase != .returning || state.boat.halted != nil }
    func nearbyReply(_ r: Reply) {
        say(r.line)
        // The answer is about the boat that Sector has just named.
        if let i = state.neighbors?.lastIndex(where: { $0.wasSent && !$0.home.isOurs }) { state.neighbors![i].relieves = r.tag == "nearbyRelieve" }
        later("nearbyRoger", in: answerTime())
    }
    func nearbyEvent(_ tag: String) {
        switch tag {
        case "nearbyAnswer": nearbyAnswer()
        case "nearbyRoger": say("nearbyRoger")
        case _ where tag.hasPrefix("nearby."): secondEvent(String(tag.dropFirst("nearby.".count)))
        default: if let h = Neighbor.Home.allCases.first(where: { tag == "nearbyJob\($0.rawValue)" }), neighbors.contains(where: { $0.home == h && $0.isOut }) { say(h.line + "Roger") }
        }
    }

    // MARK: Telling one what to do

    /// The boat that the order is about: one that could take over, or else the one that is doing so.
    private var jobIndex: Int? {
        func first(_ fits: (Neighbor) -> Bool) -> Int? { neighbors.firstIndex { $0.isFree && !$0.home.isOurs && fits($0) } }
        return canRelieve ? first { !$0.relieves } ?? first { _ in true } : first { $0.relieves && $0.phase == .transit } ?? first { _ in true }
    }
    var jobBoat: Neighbor? { jobIndex.map { neighbors[$0] } }
    func jobTitle() -> String {
        guard let n = jobBoat else { return "Give the other boat new orders" }
        return n.relieves ? "Give \(n.home.short) its own area" : state.boat.isOut && state.boat.phase != .returning ? "Have \(n.home.short) take over from 29500" : "Have \(n.home.short) take up 29500's search"
    }
    func jobAvailable() -> (allowed: Bool, note: String) {
        guard let n = jobBoat else { return (false, "No other station's boat is out.") }
        guard needsNeighbors else { return (false, "Nobody is missing any more.") }
        if state.queue.contains(where: { $0.tag == "nearbyJob\(n.home.rawValue)" }) { return (false, "Passing it on now.") }
        if n.relieves { return n.phase == .transit ? (true, "They search where nobody else is looking.") : (false, "They have taken over the search.") }
        return canRelieve ? (true, state.boat.isOut && state.boat.phase != .returning ? "29500 goes home when they get there." : "They carry on from where it stopped.") : (false, "There is nothing to take over.")
    }
    func giveJob() {
        guard let i = jobIndex else { return }
        let h = neighbors[i].home; state.neighbors![i].relieves.toggle()
        say(h.line + (neighbors[i].relieves ? "TakeOver" : "OwnArea")); later("nearbyJob\(h.rawValue)", in: answerTime())
        state.neighbors![i].plan = nil; state.neighbors![i].isOrdered = nil; state.neighbors![i].offset = nil; state.neighbors![i].phase = .transit; state.neighbors![i].route = []
    }

    // MARK: Where it searches

    /// What a boat on its plan has left to do, over the ground as the water will lie at `t`.
    private func rest(_ p: SearchPlan, leg: Int, from: Vec?, at t: Double) -> [Vec] {
        let f = frame(p, t), i = max(leg, from == nil ? 0 : 1)
        return (from.map { [f + $0] } ?? []) + p.path.dropFirst(i).map { f + $0 }
    }
    private func placeInPlan(_ n: Neighbor) -> Vec? { n.phase == .searching ? n.plan.map { n.position - frame($0, state.clock) } : n.offset }
    /// The water that boats from other stations are about to search, with the width each sees, for the suggestion the player gets.
    func neighborWater(at t: Double, except h: Neighbor.Home? = nil) -> [(path: [Vec], width: Double)] {
        neighbors.compactMap { n in
            guard n.home != h, n.isFree || n.isChecking, let p = n.plan, n.phase == .searching || n.hasLookedAgain else { return nil }
            return (rest(p, leg: n.leg, from: placeInPlan(n), at: t), width(Searcher(n.home), at: t))
        }
    }
    /// The same for everybody but one of them: 29500, the aircraft, and the other station's boat.
    private func othersWater(at t: Double, except h: Neighbor.Home) -> [(path: [Vec], width: Double)] {
        var all = neighborWater(at: t, except: h)
        if let p = state.plan, state.boat.isOut || state.boat.phase == .preparing {
            let isOnIt = [.searching, .investigating].contains(state.boat.phase) && state.boat.leg > 0
            all.append((rest(p, leg: isOnIt ? state.boat.leg : 0, from: isOnIt ? state.boat.halted?.offset : nil, at: t), sweepWidth(at: t)))
        }
        if let a = aircraftAhead(at: t) { all.append(a) }
        return all
    }
    /// How surely a boat that runs this way would see each of these, added up over its legs. The same curve as for 29500's plans.
    static func exposure(_ path: [Vec], width: Double, of points: [(Vec, Double)]) -> [Double] {
        let s = width / Spotting.shape, k = 1 / (s * 1.4142135624)
        var sum = [Double](repeating: 0, count: points.count)
        for (a, b) in zip(path, path.dropFirst()) {
            let l = a.distance(to: b); guard l > 1 else { continue }
            let u = (b - a) * (1 / l)
            for i in points.indices {
                let d = points[i].0 - a, off = d.x * u.y - d.y * u.x
                if abs(off) > 5 * s { continue }
                let along = d.x * u.x + d.y * u.y
                sum[i] += Tuning.detectionPeak * exp(-off * off / (2 * s * s)) * 0.5 * (erf((l - along) * k) + erf(along * k))
            }
        }
        return sum
    }
    /// The area this boat does most good in, leaving the water that the others are about to cover. Its own crew lays it out, as a boat that is
    /// given an area does. SOURCE for keeping apart: each unit gets an area of its own (docs/SOURCES.md, "Boats and aircraft together").
    func nextArea(for n: Neighbor) -> SearchPlan? {
        guard let c = datum, let size = likelySize, let axis = likelyAxis else { return nil }
        let now = state.clock, slow = pace(n.home) * Unit.knot, isAir = n.home.isAircraft
        func reach(_ p: Vec) -> Double? { let w = way(n.home, n.position, p); return isAir || SeaChart.now.depth(p) >= 1.5 ? Router.time(from: n.position, w, speed: knots(n.home) * Unit.knot) : nil }
        let wait = max(0, n.phase == .preparing ? n.until - now : 0), isLong = size.long > 20 * Unit.nm
        let mid = now + wait + Router.time(from: n.position, way(n.home, n.position, c), speed: knots(n.home) * Unit.knot) + (isLong ? 60 : 25) * 60
        var left = likely(at: mid)
        for (path, width) in othersWater(at: mid, except: n.home) { let e = Self.exposure(path, width: width, of: left); for i in left.indices { left[i].1 *= exp(-e[i]) } }
        let total = left.reduce(0) { $0 + $1.1 }; guard total > 0 else { return nil }
        let mean = left.reduce(Vec.zero) { $0 + $1.0 * $1.1 } * (1 / total), sees = width(Searcher(n.home), at: mid), isPlane = n.home == .plane
        // A plane needs room to turn, and its radar can see farther than the whole area is wide.
        let sweep = isPlane ? max(min(sees, size.wide / 2), Tuning.planeLane) : sees
        let long = Vec.polar(axis, size.long / 4), wide = Vec.polar(axis + 90, size.wide / 4)
        var shapes: [(PatternKind, Double, Double, Double)] = []
        for k in [1.0, 1.6, 2.4] {
            let s = nice(sweep * k)
            for legs in isPlane ? [] : [4.0, 6] { shapes.append((.expandingSquare, s, 0, s * legs)) }
            for l in isLong ? [0.15, 0.3, 0.5] : isPlane ? [0.7, 1, 1.4] : [0.4, 0.7] { for w in [0.3, 0.6] { shapes.append((.parallelTrack, s, nice(max(size.long * l, isPlane ? 8 * Unit.nm : 1000)), max(nice(size.wide * w), 2 * s))) } }
            if isLong { shapes.append((.parallelTrack, s, nice(size.long * 0.5), 2 * s)) }
        }
        var best: (plan: SearchPlan, score: Double)?
        for shift in [Vec.zero, long, long * -1, wide, wide * -1, long * 1.8, long * -1.8] {
            let center = Drifter.expectedOrigin(state.sought, state.weather, now, mid, of: mean + shift)
            for (kind, gap, length, width) in shapes {
                let p = SearchPlan(kind: kind, center: center, reference: now, heading: axis.rounded(), spacing: gap, length: length, width: width), time = p.totalLength / slow
                guard ((isPlane ? 4 : 10) * 60...(isLong ? 200 : 90) * 60).contains(time) else { continue }
                let f = frame(p, mid), e = Self.exposure(p.path.map { f + $0 }, width: sees, of: left)
                let gain = zip(left, e).reduce(0) { $0 + $1.0.1 * (1 - exp(-$1.1)) } / total, score = gain - 0.02 * time / 3600
                guard score > best?.score ?? 0.005 else { continue }
                // Deep enough all the way, and done in time to go home.
                guard let way = reach(frame(p, now) + p.path[0]) else { continue }
                let start = now + wait + way, over = [frame(p, start) + p.path[0]] + run(p, from: p.path[0], leg: 1, at: start, speed: slow).points
                guard isAir || zip(over, over.dropFirst()).allSatisfy({ SeaChart.now.isClear(from: $0, to: $1) }), spare(n, after: way, search: time, from: over.last!) > 0 else { continue }
                best = (p, score)
            }
        }
        return best?.plan
    }

    // MARK: Fuel and hours

    private func crewHours(_ n: Neighbor) -> Double { n.home == .plane ? Tuning.planeCrewHours - n.out / 3600 : Tuning.bigCrewHours(seasFeet: state.weather.seasFeet(state.clock)) - n.out / 3600 }
    /// Seconds to spare before it has to turn for home, if it first runs `after` seconds and searches for `search`. The sooner of hours and fuel.
    func spare(_ n: Neighbor, after: Double = 0, search: Double = 0, from p: Vec? = nil) -> Double { let s = spares(n, after: after, search: search, from: p); return min(s.hours, s.fuel) }
    private func spares(_ n: Neighbor, after: Double = 0, search: Double = 0, from p: Vec? = nil) -> (hours: Double, fuel: Double) {
        let p = p ?? n.position, fast = knots(n.home), slow = pace(n.home)
        let home = Router.time(from: p, way(n.home, p, n.home.dock), speed: fast * Unit.knot)
        let burn = Tuning.neighborGallonsPerHour(n.home, slow), tank = Tuning.neighborGallons(n.home) * (1 - Tuning.fuelReserve) - n.gallons
        let fuel = tank - (home + after) / 3600 * Tuning.neighborGallonsPerHour(n.home, fast) - search / 3600 * burn
        return (crewHours(n) * 3600 - after - search - home - 20 * 60, fuel / burn * 3600)
    }

    // MARK: Time

    func moveNeighbors(_ dt: Double) {
        guard state.neighbors != nil else { return }
        for i in neighbors.indices { moveNeighbor(i, dt); if isClosed { return } }
    }
    private func moveNeighbor(_ i: Int, _ dt: Double) {
        var n = neighbors[i]; let t = state.clock, was = n.position
        func keep() { state.neighbors![i] = n }
        switch n.phase {
        case .home, .noBoat, .towing: return
        case .preparing:
            guard n.home == .plane ? !planeIsDone(n) : needsNeighbors else { n.phase = .home; keep(); return }
            guard t >= n.until else { return }
            n.phase = .transit; keep(); choose(i); n = neighbors[i]
            let to = goal(n) ?? datum ?? kayak.position
            say(n.home.line + "Out", ["time": Clock.text(t + Router.time(from: n.position, way(n.home, n.position, to), speed: knots(n.home) * Unit.knot))]); return
        case .recovering: return                             // `moveHandover` brings them in
        case .alongside:
            n.out += dt; n.gallons += dt / 3600 * Tuning.neighborGallonsPerHour(n.home, 0)
            if t >= n.until { n.phase = .transit; n.plan = nil; n.offset = nil; n.relieves = false }
            keep(); if n.phase == .transit, needsNeighbors { choose(i) }; return
        case .transit, .searching, .standingBy, .closing, .returning: break
        }
        if n.phase != .returning, n.home == .plane ? planeIsDone(n) : !needsNeighbors { if n.home == .plane { planeClears(i) }; sendHome(i); n = neighbors[i] }
        let fast = knots(n.home), slow = pace(n.home)
        n.speedKnots = n.phase == .standingBy ? (n.home == .plane ? slow : 0) : n.phase == .searching ? slow : fast
        n.out += dt; n.gallons += dt / 3600 * Tuning.neighborGallonsPerHour(n.home, n.speedKnots)
        if t.truncatingRemainder(dividingBy: 20) == 0, n.trail.last != n.position { n.trail.append(n.position) }
        var ran = n.speedKnots * Unit.knot * dt
        switch n.phase {
        case .returning:
            if n.follow(ran) { n.phase = .home; n.speedKnots = 0; if n.home.isOurs { n.until = t + Tuning.secondTurnaround(n.home) * 60 } }
            keep(); return
        case .closing where n.home == .plane: keep(); planeChecks(i, ran); return
        case .closing:
            // Somebody else may have got there first.
            guard let k = n.sighted, state.story == nil || lookedFor.contains(k) else { n.sighted = nil; n.plan = nil; keep(); choose(i); return }
            let to = state.story == nil ? state.truth.position : place(of: k)
            n.route = [to]; let there = n.follow(ran); if there { n.sighted = nil }; keep()
            if there { found(i, k, at: to) }
            return
        case .standingBy:
            if n.home == .plane { circle(&n, ran) }
            keep(); if t >= n.until { state.neighbors![i].until = t + Tuning.neighborWaits; choose(i) }
        case .searching:
            ran = n.search(ran, before: frame(n.plan!, t - dt), now: frame(n.plan!, t)); keep()
        default:
            guard let to = goal(n) else { keep(); choose(i); break }
            if n.route.isEmpty || n.route.last!.distance(to: to) > 2000 { n.route = way(n.home, n.position, to) } else { n.route[n.route.count - 1] = to }
            // The last stretch may have swung across a breakwater or a shoal since it was laid out.
            if n.route.count == 1, !n.home.isAircraft, SeaChart.now.contains(n.position), !SeaChart.now.isClear(from: n.position, to: to) { n.route = way(n.home, n.position, to) }
            let there = n.follow(ran); keep()
            // Much may have been searched since it left its dock.
            if !n.hasLookedAgain, !n.relieves, n.plan != nil, ([n.position] + n.route).length < Tuning.neighborNear * fast * Unit.knot { state.neighbors![i].hasLookedAgain = true; choose(i) }
            else if there { arrived(i) }
        }
        guard state.neighbors![i].isFree else { return }
        look(i, from: was, run: ran, factor: state.neighbors![i].phase == .searching ? 1 : 0.4)
        guard !isClosed, state.neighbors![i].isFree else { return }
        n = neighbors[i]
        if n.phase == .searching, let p = n.plan, n.leg >= p.path.count { state.neighbors![i].plan = nil; state.neighbors![i].offset = nil; state.neighbors![i].searches += 1; choose(i, tells: true) }
        let left = spares(n), h = n.home
        if isTooRough(h) { say(h.line + "Rough", ["seas": Self.feet(state.weather.seasFeet(t))]); sendHome(i) }
        else if min(left.hours, left.fuel) < 0 { say(h.line + (left.fuel < left.hours ? "Fuel" : "Hours")); sendHome(i) }
        else if min(left.hours, left.fuel) < Tuning.lowWarningMinutes * 60, !n.saidLow { state.neighbors![i].saidLow = true; say(h.line + "Low") }
    }
    func sendHome(_ i: Int) {
        if neighbors[i].home == .plane { dropEcho(i); state.neighbors![i].sighted = nil }
        state.neighbors![i].phase = .returning; state.neighbors![i].plan = nil; state.neighbors![i].offset = nil
        state.neighbors![i].route = way(neighbors[i].home, neighbors[i].position, neighbors[i].home.dock)
    }
    /// Where a boat on its way is going: to the boat it relieves, to the sailboat somebody has found, or to the start of its own area.
    private func goal(_ n: Neighbor) -> Vec? {
        if state.kind == .overdue, story.isLocated { return state.truth.position }
        if n.relieves, n.plan == nil {
            if state.boat.isOut, state.boat.phase != .returning { return state.boat.position }
            if let h = state.boat.halted { return frame(h.plan, state.clock) + h.offset }
        }
        return n.plan.map { frame($0, state.clock) + (n.offset ?? $0.path[n.leg > 0 ? n.leg - 1 : 0]) } ?? (n.home == .plane ? datum : nil)
    }
    /// Gives a boat its next area, unless it is on its way to relieve 29500.
    /// `tells` is for a boat that has just finished an area. Otherwise it says where it searches when it gets there.
    func choose(_ i: Int, tells: Bool = false) {
        var n = neighbors[i]; n.told = tells
        if n.sighted != nil { n.sighted = nil }
        if state.kind == .overdue, story.isLocated, n.home.isAircraft { sendHome(i); return }
        if state.kind == .overdue, story.isLocated { n.phase = .transit; n.plan = nil; n.route = []; state.neighbors![i] = n; return }
        if n.relieves, canRelieve { return }
        n.relieves = false; n.offset = nil; n.leg = 0; n.route = []; n.isOrdered = nil; n.plan = nextArea(for: n)
        if let p = n.plan { n.phase = .transit; if tells { say(n.home.line + "Next", ["pattern": Self.word(p.kind)]) } }
        else {
            // Nothing worth running now. It waits where it is, and the crew looks at it again in a while.
            if n.phase != .standingBy { n.until = state.clock + Tuning.neighborWaits; if tells { say(n.home.line + "Done") } }
            if n.home == .plane { n.radar?.waits = datum }
            n.phase = SeaChart.now.contains(n.position) || n.home == .plane && n.position.distance(to: datum ?? kayak.position) < Tuning.planeNear ? .standingBy : .transit
        }
        state.neighbors![i] = n
    }
    private func arrived(_ i: Int) {
        var n = neighbors[i]; let t = state.clock
        if state.kind == .overdue, story.isLocated { if state.boat.phase != .investigating { takeInTow(i) }; return }
        if n.relieves, n.plan == nil { relieve(i); return }
        guard let p = n.plan else { if n.home == .plane { choose(i) }; return }
        n.phase = .searching; n.leg = max(n.leg, 1); n.speedKnots = pace(n.home); state.neighbors![i] = n
        if n.home == .plane { if n.offset == nil, !n.told { planeStarts(i) } } else if n.offset == nil, !n.told { say(n.home.line + "Scene", place(frame(p, t)).merging(["pattern": Self.word(p.kind)]) { a, _ in a }) }
        state.neighbors![i].offset = nil
    }
    /// It takes over the pattern where 29500 is in it, and 29500 goes home.
    private func relieve(_ i: Int) {
        let isHere = state.boat.isOut && state.boat.phase != .returning
        // A crew that is looking at something finishes that first.
        if isHere, [.investigating, .assisting, .recovering, .towing].contains(state.boat.phase) { return }
        var n = neighbors[i]; let line = n.home.line, h = state.boat.halted
        let isOnIt = state.boat.phase == .searching || !isHere
        if isOnIt, let h { n.plan = h.plan; n.leg = h.leg; n.offset = h.offset; n.phase = .transit }
        else if isHere, let p = state.plan { n.plan = p; n.leg = state.boat.phase == .searching ? state.boat.leg : 0; if n.leg > 0 { n.offset = state.boat.position - frame(p, state.clock) }; n.phase = .transit }
        n.relieves = false; n.route = []; n.searches = max(n.searches, 1)
        // Too long for what this crew has left? Then it picks its own.
        if let p = n.plan, spare(n, search: rest(p, leg: n.leg, from: n.offset, at: state.clock).length / (searchKnots(seasFeet: state.weather.seasFeet(state.clock)) * Unit.knot)) < 0 { n.plan = nil; n.leg = 0; n.offset = nil }
        state.neighbors![i] = n
        say(line + (isHere ? "Takes" : "Picks")); story.used.append("relieved")
        if isHere {
            takeBack { $0.replies.contains { [.square, .tracks].contains($0.effect) || ["resume", "resumeNew"].contains($0.tag) } }
            schedule(.returning, in: 6); goHome()
        }
        state.boat.halted = nil; cachedSuggestionReset()
        if n.plan == nil { choose(i) }
    }

    // MARK: Lookouts

    /// The same spotting curve as for the station's own boat, with as many eyes aboard.
    private func look(_ i: Int, from was: Vec, run: Double, factor: Double) {
        if neighbors[i].home == .plane { planeLooks(i, from: was, run: run, factor: factor); return }
        let t = state.clock, n = neighbors[i], v = state.truth
        guard SeaChart.now.contains(n.position), run > 0 || n.phase == .standingBy, n.sighted == nil else { return }
        let isAir = n.home.isAircraft
        state.neighbors![i].sweeps.append(Sweep(time: t, position: n.position, run: run, width: width(Searcher(n.home), at: t) * factor, target: state.story == nil ? nil : state.sought))
        // Once 29500 is closing on something, it makes the rescue.
        guard !state.isRescued, state.boat.phase != .investigating else { return }
        if state.story != nil { if let hit = spot(from: n.position, run: run, factor: factor, air: isAir) { sees(i, hit.target, at: hit.position) }; return }
        guard v.onSurface(t), !SeaChart.now.crossesBreakwater(n.position, v.position) else { return }
        let d = v.position - n.position
        let sees = isAir ? Spotting.sweepWidth(state.weather, t, .person, lifeJacket: v.lifeJacket ? 1 : 0, air: true) : Spotting.sweepWidth(state.weather, t, lifeJacket: v.lifeJacket ? 1 : 0)
        let h = Spotting.hazard(distanceSquared: d.x * d.x + d.y * d.y, run: run, sweep: sees * factor)
        if h > 0, state.random.chance(1 - exp(-h)) { self.sees(i, .person, at: v.position) }
    }
    /// It leaves its pattern and goes to what its lookouts have seen.
    private func sees(_ i: Int, _ k: Target, at p: Vec) {
        state.neighbors![i].phase = .closing; state.neighbors![i].sighted = k; state.neighbors![i].route = [p]; state.neighbors![i].relieves = false
        if neighbors[i].position.distance(to: p) > 400 { say(neighbors[i].home.line + "Sees") }
    }
    private func found(_ i: Int, _ k: Target, at p: Vec) {
        let t = state.clock, n = neighbors[i], line = n.home.line, v = state.truth, how = !v.alive(t) ? 2 : v.exhaustion > t ? 0 : 1
        func log(_ what: String) { state.contacts = contacts + [Contact(boat: n.home.contact, time: t, position: p, what: what, isPaddler: true)] }
        func stop(_ phase: Neighbor.Phase) { state.neighbors![i].position = p; state.neighbors![i].speedKnots = 0; state.neighbors![i].route = []; state.neighbors![i].phase = phase; state.neighbors![i].until = t + Tuning.neighborAlongside }
        if n.home.isAircraft { reports(i, k, at: p); return }
        if k == .sailboat { story.isLocated = true; state.truth.position = p; located(60); log(Self.word(k)); state.neighbors![i].position = p; takeInTow(i); return }
        if k == .toy, more.isOff {
            log("the empty raft"); state.contacts![contacts.count - 1].isPaddler = false
            emptyToy(at: p, byAir: true, line: line + "ToyEmpty"); return
        }
        if state.kind == .sinking {
            log(Self.word(k)); stop(.alongside)
            switch k {
            case .raft: say(line + "Raft", ["count": String(story.people - 1)]); rescuedRaft(at: p); passedOver(0)
            case .powerboat: story.found = t; story.raftFound = t; say(line + "All", ["count": String(story.people)]); finish(.takenOff)
            default: story.found = t; say(line + "Person", ["how": Script.list("how")[how]]); passedOver(how)
            }
            return
        }
        // One search, and whoever it was for is aboard.
        if state.kind == .hoax { story.found = t; story.worst = how }
        log(state.kind == .hoax ? "the boat" : "the \((state.kind ?? .kayak).person)"); stop(.recovering)
        let who = Script.list("nearbyWho")[state.kind == .floatie ? 2 : state.kind == .overboard ? 1 : state.kind == .hoax ? 3 : 0]
        begin(n.home.carrier, how, call: say(line + "Found", ["who": who, "how": Script.list("how")[how]]))
    }
    /// Alongside the overdue sailboat, it tows her in itself. From here it is a tow like any other.
    private func takeInTow(_ i: Int) {
        let t = state.clock, n = neighbors[i]
        guard story.found == nil else { return }
        story.found = t; story.isSecured = true; story.used += ["commercial", "neighborTow"]; state.neighbors![i].phase = .towing; state.neighbors![i].plan = nil
        var a = Asset(n.home.kind, at: state.truth.position, until: t + Tuning.towRigMinutes * 60); a.phase = .working; a.heading = n.heading; story.assets.append(a)
        takeBack(from: .windrose)        // they talk with the boat beside them now
        say(n.home.line + "Sail", ["count": String(story.people)]); boatIsFree()
    }

    // MARK: On the chart

    /// Each as one of the helpers, which the chart, the cards and the countdowns already know how to show. One with a tow is a real one by then.
    var neighborAssets: [Asset] {
        neighbors.filter { ![.noBoat, .home, .towing].contains($0.phase) }.map { n in
            var a = Asset(n.home.kind, at: n.position, until: n.until)
            a.phase = switch n.phase { case .preparing: .getting; case .searching: .searching; case .alongside, .recovering: .working; case .returning: .leaving; default: .coming }
            a.heading = n.heading; a.speedKnots = n.speedKnots; a.route = n.route; a.plan = n.plan; a.leg = n.leg
            return a
        }
    }
    func neighbor(_ k: Asset.Kind) -> Neighbor? { neighbors.first { $0.home.kind == k && $0.phase != .towing } }
    func note(_ n: Neighbor) -> String {
        switch n.phase {
        case .preparing: "Getting ready"
        case .transit: state.kind == .overdue && story.isLocated ? "On the way to the sailboat" : n.relieves ? "On the way to relieve 29500" : n.searches == 0 ? "On the way to the search" : "Moving to its next area"
        case .searching: "Searching"
        case .standingBy: n.sighted != nil ? n.home == .plane ? "Over them, circling" : "Over them, holding" : "Standing by"
        case .closing: n.home == .plane && n.radar?.checking != nil ? "Checking a radar contact" : "Checking a sighting"
        case .alongside: "Taking them aboard"
        case .recovering: state.handover?.moored != nil ? "At the dock" : "Bringing them in"
        case .towing: "Towing them in"
        default: "Returning to \(n.home.station)"
        }
    }
    /// The way it means to go, and while it searches the lanes it has left.
    func course(_ n: Neighbor) -> [Vec] {
        if n.phase == .searching, let p = n.plan { return [n.position] + rest(p, leg: n.leg, from: nil, at: state.clock) }
        return n.route.isEmpty ? [] : [n.position] + n.route
    }
    /// What it said about its own fuel and hours, which its crew reports to the one who runs the search.
    func endurance(_ k: Asset.Kind) -> (fuel: Double, hours: Double)? { neighbor(k).map { (max(0, 1 - $0.gallons / Tuning.neighborGallons($0.home)), max(0, crewHours($0))) } }
    var neighborTracks: [[Vec]] { neighbors.filter { $0.isOut || !$0.trail.isEmpty }.map { $0.trail + ($0.isOut ? [$0.position] : []) } }

    // MARK: Bringing someone in

    func carrier(_ boat: Int) -> Int? { neighbors.firstIndex { $0.home.carrier == boat } }
    /// One step toward the landing with a survivor aboard. True once it is there.
    func sailNeighbor(_ boat: Int, to goal: Vec, _ dt: Double) -> Bool {
        guard let i = carrier(boat) else { return true }
        var n = neighbors[i]; let way = Router.route(from: n.position, to: goal) ?? [goal]
        n.speedKnots = Harbor.speed(knots(n.home) * Unit.knot, at: n.position, goingIn: true) / Unit.knot; n.route = way; n.out += dt
        let there = n.follow(n.speedKnots * Unit.knot * dt) || n.position.distance(to: goal) < 1; if there { n.speedKnots = 0 }
        state.neighbors![i] = n; return there
    }
    func carrierSpeed(_ boat: Int) -> Double? { carrier(boat).map { knots(neighbors[$0].home) * Unit.knot } }
}

extension Neighbor {
    /// Along the route. True on arrival.
    mutating func follow(_ distance: Double) -> Bool {
        var left = distance
        while let next = route.first {
            let d = position.distance(to: next); if d > 1 { heading = position.bearing(to: next) }
            if d > left { position += (next - position) * (left / d); return false }
            position = next; left -= d; route.removeFirst()
        }
        return true
    }
    /// Along the pattern, which drifts. Returns how far it ran through the water.
    mutating func search(_ distance: Double, before: Vec, now: Vec) -> Double {
        guard let path = plan?.path else { return 0 }
        var rel = position - before, left = distance
        while leg < path.count {
            let goal = path[leg], d = rel.distance(to: goal); if d > 1 { heading = rel.bearing(to: goal) }
            if d > left { rel += (goal - rel) * (left / d); left = 0; break }
            rel = goal; left -= d; leg += 1
        }
        // A leg that has drifted onto a breakwater or a shoal is cut short.
        if home.isAircraft || SeaChart.now.isClear(from: position, to: now + rel) { position = now + rel } else { leg += 1 }
        return distance - left
    }
}
private extension Array where Element == Vec { var length: Double { zip(self, dropFirst()).reduce(0) { $0 + $1.0.distance(to: $1.1) } } }

extension Script {
    static let nearbyLists: [String: [String]] = [
        "nearbyStation": ["Manistee", "Muskegon"],
        "nearbyBoat": ["a forty-seven-foot motor lifeboat", "a forty-five-foot response boat"],
        "nearbyWho": ["your paddler", "the missing crewman", "both children", "the people from the boat"],
    ]
    /// Text only until they are recorded. "Relieve" and "has the search" are ordinary words for it; no published script for the handover was found.
    static let nearbyLines: [Line] = [
        Line("askNearby", .station, "Sector Lake Michigan, Station Ludington. Request another boat for this search. Over."),
        Line("nearbyYes", .sector, "Station Ludington, Sector. Station {station:nearbyStation} is sending {boat:nearbyBoat}. On scene in about {eta:longEta}. How do you want to use them? Over."),
        Line("nearbyNo", .sector, "Station Ludington, Sector. Station {station:nearbyStation} has no boat and crew free. Over."),
        Line("nearbyBeside", .station, "Sector, Station Ludington. Have them search an area of their own. Over."),
        Line("nearbyRelieve", .station, "Sector, Station Ludington. Have them relieve two nine five zero zero and take over the search. Over."),
        Line("nearbyRoger", .sector, "Station Ludington, Sector, roger. We'll pass it on. Out."),
    ] + Neighbor.Home.allCases.filter { $0 != .plane }.flatMap(calls)
    private static func calls(_ h: Neighbor.Home) -> [Line] {
        let id = h.line, who = h.speaker, home = h.isAircraft ? "the air station" : h.station, call = h.call, first = h == .muskegon ? "Station Ludington, this is the Station Muskegon boat" : "Station Ludington, \(call.prefix(1).lowercased() + call.dropFirst())", s = h.opening
        return [
            Line(id + "Out", who, "\(first). Under way from \(home) with a crew of four. We'll be with you at {time:@}. Over."),
            Line(id + "Scene", who, "\(s). On scene and starting our search, {pattern:pattern}, centered on {lat:#} north, {lon:#} west. Over."),
            Line(id + "Next", who, "\(s). Area complete, nothing sighted. Starting the next one, {pattern:pattern}. Over."),
            Line(id + "Done", who, "\(s). Area complete, nothing sighted. Standing by. Over."),
            Line(id + "Sees", who, "\(s). We have something in sight and we're closing to check it. Over."),
            Line(id + "Takes", who, "\(s). We've relieved five zero zero, and we have the search. Over."),
            Line(id + "Picks", who, "\(s). We're where five zero zero left the search, and we're carrying on from here. Over."),
            Line(id + "TakeOver", .station, "\(call), Station Ludington. Take over the search from two nine five zero zero. Over."),
            Line(id + "OwnArea", .station, "\(call), Station Ludington. Search an area of your own. Over."),
            Line(id + "Roger", who, "\(s), roger. Out."),
            Line(id + "Low", who, "\(s). Thirty minutes of search time left, then we return to \(home). Over."),
            Line(id + "Hours", who, "\(s). We're at our crew hours limit, returning to \(home). Over."),
            Line(id + "Fuel", who, "\(s). We're down to our fuel reserve and returning to \(home). Over."),
            Line(id + "Rough", who, "\(s). Seas are {seas:seas}, past our limits. Returning to \(home). Over."),
            Line(id + "Found", who, "\(s). We have {who:nearbyWho} aboard. {how:how}. Heading in. Over."),
            Line(id + "Person", who, "\(s). We have recovered one person from the water. {how:how}. Over."),
            Line(id + "Raft", who, "\(s). We're at the raft, and we have {count:count} people aboard. Over."),
            Line(id + "All", who, "\(s). We have all {count:count} people off the boat. Over."),
            Line(id + "ToyEmpty", who, "\(s). We have the raft, and there's nobody on it. Position {lat:#} north, {lon:#} west. Over."),
            Line(id + "Sail", who, "\(s). Alongside the Windrose. The mast is down and the engine is flooded. {count:count} persons on board, tired and cold. We're taking them in tow to Ludington. Over."),
            Line(h.kind.rawValue + "Home", who, "\(s). The Windrose is tied up in the harbor and everyone's ashore. Over."),
            Line(id + "Medic", .station, "\(call), Station Ludington, roger. An ambulance will meet you at {landing:landing}. Over."),
            Line(id + "None", who, "\(s). Moored at {landing:landing}. We need an ambulance here. Over."),
            Line(id + "Waits", who, "\(s). Moored at {landing:landing}. The ambulance isn't here yet. Over."),
            Line(id + "Then", who, "\(s). The medics have the patient. Over."),
            Line(id + "Handover", who, "\(s). Moored at {landing:landing}. The medics have the patient. Over."),
        ]
    }
}
