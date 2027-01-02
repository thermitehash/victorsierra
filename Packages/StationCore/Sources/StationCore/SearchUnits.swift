import Foundation

// A search pattern for everyone the station commands. Heather, January 1, 2027: "Allow user to set search patterns for all boats and aircraft. They are ic."
//
// SOURCE that one person decides this for all: the search mission coordinator "usually assigns an SRU to each subarea, designates search pattern execution and
// direction of pattern creep" (SAR Addendum M16130.2D, H.6.3(a)). In the game that is the station, a simplification: Sector would do it, or the on-scene coordinator.
// A boat of the sheriff's or the city's gets an area in plain words instead: "Maybe an order to marine patrol like search along the shore or breakwater etc" (Heather).

/// Somebody who can be given a search pattern.
public enum Searcher: String, Codable, CaseIterable, Sendable {
    case boat, aircraft, manistee, muskegon
    /// The second boat and aircraft. Added with the order book.
    case boat2, aircraft2
    /// The long-range search plane. Added in build 26.
    case plane
    public var name: String { switch self { case .boat: "29500"; case .aircraft: "Rescue 6059"; case .manistee: Neighbor.Home.manistee.name; case .muskegon: "Muskegon boat"; case .boat2: StationSheet.here.asset(.boat2)?.name ?? "Boat 2"; case .aircraft2: StationSheet.here.asset(.aircraft2)?.name ?? "Aircraft 2"; case .plane: "Rescue 2017" } }
    var home: Neighbor.Home? { switch self { case .boat, .aircraft: nil; case .manistee: .manistee; case .muskegon: .muskegon; case .boat2: .boat2; case .aircraft2: .air2; case .plane: .plane } }
    public var isAircraft: Bool { self == .aircraft || self == .aircraft2 || self == .plane }
    var speaker: Speaker { home?.speaker ?? (self == .aircraft ? .helo : .rescue29) }
    /// How its radio lines begin.
    var line: String { home?.line ?? "helo" }
    /// On the chart.
    public var ship: Ship { switch self { case .boat: .ours; case .aircraft: .helicopter; default: Ship(home!.kind) } }
    public init?(_ s: Ship) { guard let u = Self.allCases.first(where: { $0.ship == s }) else { return nil }; self = u }
    init(_ h: Neighbor.Home) { self = switch h { case .manistee: .manistee; case .muskegon: .muskegon; case .boat2: .boat2; case .air2: .aircraft2; case .plane: .plane } }
}

/// A pattern that has been sent and not yet answered.
struct Assignment: Codable, Equatable { var to: Searcher, plan: SearchPlan }

extension Game {
    // MARK: Who can be given one

    /// Everyone who would take a search pattern now, 29500 first.
    public var searchers: [Searcher] { Searcher.allCases.filter(canSearch) }
    public func canSearch(_ u: Searcher) -> Bool {
        if u == .boat { return orders.contains(.search) && available(.search).allowed }
        // Whether they are out at all comes first: it is asked at every step of the clock, and mostly the answer is no.
        if let h = u.home { guard neighbors.contains(where: { $0.home == h && ($0.isFree || $0.isChecking) && ($0.home != .plane || $0.sighted == nil) }) else { return false } }
        guard !isClosed, isLooking, state.handover == nil || state.kind?.hasTwoSearches == true, hasDatum else { return false }
        if u.home != nil { return !(state.kind == .overdue && story.isLocated) }
        guard let a = aircraftOnCase, [.coming, .searching].contains(a.phase), let s = state.flight else { return false }
        return !s.isLocated && s.guided == nil && s.lift?.goal == nil && s.airPump?.isAwaited != true && s.release?.freed == nil && !lookedFor.isEmpty && heloCanSearch
    }
    private var others: [Searcher] { Searcher.allCases.filter { $0 != .boat && canSearch($0) } }
    func patternOrders() -> [Order] { state.handover == nil && (state.assigned?.isEmpty == false || Searcher.allCases.contains { $0 != .boat && canSearch($0) }) ? [.pattern] : [] }
    func patternDetail() -> String { others.count == 1 ? others[0].name : "another crew" }
    func patternAvailable() -> (allowed: Bool, note: String) {
        guard !others.isEmpty else { return (false, "Nobody else is free to search.") }
        return (true, others.count == 1 ? pattern(of: others[0]) == nil ? "They search the way their own crew laid out." : "Replaces the pattern you gave them." : "For \(others.map(\.name).joined(separator: " or ")).")
    }
    /// The pattern that the player gave them, if they are still on it.
    public func pattern(of u: Searcher) -> SearchPlan? {
        switch u {
        case .boat: state.plan
        case .aircraft: aircraftOnCase == nil ? nil : state.flight?.brief?.plan
        default: neighbors.first { $0.home == u.home && $0.isOrdered == true }?.plan
        }
    }

    // MARK: How each would run it

    private func searchSpeed(_ u: Searcher) -> Double { (u == .plane ? Tuning.planeSearchKnots : u.isAircraft ? Tuning.heloSearchKnots : searchKnots(seasFeet: state.weather.seasFeet(state.clock))) * Unit.knot }
    func width(_ u: Searcher, at t: Double) -> Double { u == .plane ? planeLook(at: t).width : u.isAircraft ? Spotting.sweepWidth(state.weather, t, state.sought, lifeJacket: 0.5, air: true) : sweepWidth(at: t) }
    /// How far apart lanes should be for them to see everything between, for the size of the planner's steps.
    public func laneWidth(_ u: Searcher) -> Double { nice(max(width(u, at: state.clock), 100)) }
    private func timing(_ p: SearchPlan, _ u: Searcher) -> (transit: Double, search: Double) {
        let to = frame(p, state.clock) + p.path[0], search = p.totalLength / searchSpeed(u)
        if u == .aircraft { return ((aircraftOnCase?.position ?? to).distance(to: to) / (Tuning.heloKnots * Unit.knot), search) }
        guard let n = neighbors.first(where: { $0.home == u.home }) else { return (0, search) }
        return (Router.time(from: n.position, way(n.home, n.position, to), speed: knots(n.home) * Unit.knot), search)
    }
    /// The plan over the ground, as they would run it.
    public func groundTrack(_ p: SearchPlan, for u: Searcher) -> (points: [Vec], centers: [Vec]) {
        if u == .boat { return groundTrack(p) }
        let start = state.clock + timing(p, u).transit, c = frame(p, start), rest = run(p, from: p.path[0], leg: 1, at: start, speed: searchSpeed(u))
        return ([c + p.path[0]] + rest.points, [c] + rest.centers)
    }
    /// A Victor Sierra gets its second pass if there is time for it, as 29500's does.
    public func flown(_ p: SearchPlan, for u: Searcher) -> SearchPlan {
        if u == .boat { return flown(p) }
        guard p.kind == .victorSierra else { return p }
        var twice = p; twice.passes = 2
        let isLong = u == .aircraft && timing(twice, u).transit + timing(twice, u).search > aircraftTime
        return refusal(twice, u) == nil && !isLong ? twice : p
    }
    /// Seconds before the aircraft has to leave.
    private var aircraftTime: Double { aircraftOnCase.map { max(0, heloLeaves($0) - state.clock) } ?? 0 }
    public func estimate(_ p: SearchPlan, for u: Searcher) -> (chance: Double, onScene: Double, minutes: Double, passes: Int) {
        if u == .boat { return estimate(p) }
        let t = timing(p, u); return (chance(p, u), state.clock + t.transit, t.search / 60, flown(p, for: u).passes ?? 1)
    }
    /// What the player should know before sending it. Nil when there is nothing.
    public func caution(_ p: SearchPlan, for u: Searcher) -> String? {
        if u == .plane, refusal(p, u) == nil, p.kind == .expandingSquare || p.spacing < Tuning.planeLane { return p.kind == .expandingSquare ? "Short legs waste a plane's time in turns. Parallel tracks suit it better." : "Lanes under a mile apart are hard for a plane to fly." }
        guard u == .aircraft, refusal(p, u) == nil else { return nil }
        let t = timing(p, u), left = aircraftTime - t.transit
        return t.search > left ? "They have fuel for about \(max(10, Int((left / t.search * 10).rounded()) * 10))% of it." : nil
    }

    /// Two boats, or a boat on a search like that and another given one. SOURCE: two craft never run a Victor Sierra together (SAR Unit Operations CI 16101.13, 4.8.6).
    func crossesSectors(_ p: SearchPlan, except u: Searcher) -> Bool {
        guard p.kind == .victorSierra, !u.isAircraft else { return false }
        var all: [SearchPlan] = neighbors.compactMap { Searcher($0.home) != u && !$0.home.isAircraft && $0.isFree ? $0.plan : nil } + (state.assigned ?? []).filter { $0.to != u && !$0.to.isAircraft }.map(\.plan)
        if u != .boat, state.boat.isOut, state.boat.phase != .returning, let q = state.plan { all.append(q) }
        let t = state.clock
        return all.contains { $0.kind == .victorSierra && frame($0, t).distance(to: frame(p, t)) < $0.spacing + p.spacing }
    }
    private func refusal(_ p: SearchPlan, _ u: Searcher) -> String? {
        let t = timing(p, u)
        if u == .aircraft { return t.transit + 10 * 60 > aircraftTime ? "heloNoFuel" : nil }       // GUESS: ten minutes there is the least worth flying to
        guard let n = neighbors.first(where: { $0.home == u.home }) else { return nil }
        if u == .plane, p.kind == .victorSierra { return "planeTurns" }
        let pts = groundTrack(p, for: u).points, c = SeaChart.now
        if !u.isAircraft, c.depth(pts[0]) < 1.5 || !zip(pts, pts.dropFirst()).allSatisfy({ c.isClear(from: $0, to: $1) }) { return n.home.line + "Shoal" }
        if crossesSectors(p, except: u) { return n.home.line + "Sectors" }
        return spare(n, after: t.transit, search: t.search, from: pts.last!) > 0 ? nil : n.home.line + "TooLong"
    }
    /// Why they would turn it down, in the crew's words.
    public func objection(to p: SearchPlan, for u: Searcher) -> String? {
        u == .boat ? objection(to: p) : refusal(p, u).map { Script.pieces($0, [:]).1.map(\.text).joined() }
    }

    // MARK: The station's suggestion

    public func suggestion(for u: Searcher) -> (plan: SearchPlan, chance: Double, why: String)? {
        if u == .boat { return suggestion() }
        guard canSearch(u) else { return nil }
        if u == .aircraft {
            guard let b = briefing(nil) else { return nil }
            let p = heloArea(b, at: b.center, sharing: false)
            return (p, chance(p, u), "The whole likely area. It's what they fly on their own.")
        }
        guard let n = neighbors.first(where: { $0.home == u.home }), let p = nextArea(for: n) else { return nil }
        return (p, chance(p, u), "Water nobody else is about to search, with time to get home.")
    }
    /// The chance that this finds them in water the others are likely to leave them in.
    private func chance(_ p: SearchPlan, _ u: Searcher) -> Double {
        let k = timing(p, u), t = state.clock + k.transit + k.search / 2
        var left = likely(at: t); let total = left.reduce(0) { $0 + $1.1 }; guard total > 0 else { return 0 }
        func cover(_ path: [Vec], _ width: Double) { let h = hazards(path, sweep: width, left); for i in left.indices { left[i].1 *= exp(-h[i]) } }
        if u != .aircraft, let a = aircraftAhead(at: t) { cover(a.path, a.width) }
        for o in neighborWater(at: t, except: u.home) { cover(o.path, o.width) }
        if state.boat.isOut, state.boat.phase != .returning, let q = state.plan { let f = frame(q, t); cover(q.path.dropFirst(max(0, state.boat.leg - 1)).map { f + $0 }, sweepWidth(at: t)) }
        let before = left.reduce(0) { $0 + $1.1 }, f = frame(p, t)
        cover(p.path.map { f + $0 }, width(u, at: t))
        return (before - left.reduce(0) { $0 + $1.1 }) / total
    }

    // MARK: Sending it

    /// Gives somebody a search pattern. It waits while the station talks with somebody else. Nil when the crew turns it down.
    public func send(_ p: SearchPlan, to u: Searcher) -> Bool? {
        if u == .boat { return send(p) }
        guard canSearch(u) else { return nil }
        guard refusal(p, u) == nil, isBusy(for: u.speaker) else { return assign(p, to: u) ? true : nil }
        state.held = heldOrders.filter { !($0.isPlan && $0.unit == u) } + [HeldOrder(order: Order.pattern.rawValue, plan: p, since: state.clock, to: u.speaker, unit: u)]; return false
    }
    /// The same at once. False if the crew refuses it.
    @discardableResult
    func assign(_ p: SearchPlan, to u: Searcher) -> Bool {
        if u == .boat { return order(p) }
        guard canSearch(u) else { return false }
        let taken = addressing(u.speaker) { () -> Bool in
            note(.pattern, to: u.speaker)
            say(u.line + "Plan", place(frame(p, state.clock)).merging(["pattern": Self.word(p.kind), "heading": three(p.heading)]) { a, _ in a })
            stamp(.pattern)
            if let no = refusal(p, u) { state.log.refusals += 1; say(no); return false }
            // Graded like 29500's plans, against what the station would have suggested. They don't count as somebody else's water while they are weighed.
            let mine = chance(p, u), best = suggestion(for: u)?.chance ?? mine
            state.log.given = (state.log.given ?? []) + [.init(time: state.clock, chance: mine, best: best, kind: p.kind)]
            state.assigned = (state.assigned ?? []).filter { $0.to != u } + [Assignment(to: u, plan: flown(p, for: u))]
            later("pattern." + u.rawValue, in: answerTime()); return true
        }
        if taken { expectAnswer(from: u.speaker) }
        return taken
    }
    /// They read it back and go.
    func patternEvent(_ tag: String) {
        guard let u = Searcher(rawValue: String(tag.dropFirst("pattern.".count))), let a = state.assigned?.first(where: { $0.to == u }) else { return }
        state.assigned!.removeAll { $0.to == u }; if state.assigned!.isEmpty { state.assigned = nil }
        // Something has come up since: they have seen somebody, or are on their way home, and have said so.
        guard canSearch(u) else { return }
        let p = a.plan, k = timing(p, u).transit
        if u == .aircraft {
            guard let i = story.assets.lastIndex(where: { $0.kind == .helicopter }) else { return }
            var b = briefing(nil); b?.plan = p; b?.center = p.center; b?.time = p.reference; story.brief = b; story.assets[i].plan = nil
        } else if let i = neighbors.firstIndex(where: { $0.home == u.home }) {
            state.neighbors![i].take(p)
        }
        cachedSuggestionReset()
        let near = k < Tuning.nearlyThere
        say(u.line + (near ? "PlanNear" : "PlanRoger"), ["pattern": Self.word(p.kind)].merging(near ? [:] : ["time": Clock.text(state.clock + k)]) { a, _ in a })
    }
    /// The aircraft has new fuel. It hears the newest, and goes back to the pattern it was given if it had one.
    func backFromFuel() { var b = briefing(); if let old = story.brief, let p = old.plan, old.sought == state.sought { b?.plan = p; b?.clear = nil; b?.center = p.center; b?.time = p.reference }; story.brief = b }
    /// The aircraft has flown the pattern it was given. It goes on over the whole area, with the news it had.
    func finishedPattern() {
        guard let old = story.brief, old.plan != nil else { return }
        var b = briefing(nil); b?.news = old.news; story.brief = b; say("heloPlanDone")
    }
}
private extension Neighbor {
    mutating func take(_ p: SearchPlan) {
        plan = p; isOrdered = true; relieves = false; hasLookedAgain = true; told = false; offset = nil; leg = 0
        // A plane that is looking at an echo does that first.
        if !isChecking { route = []; phase = .transit }
    }
}

// MARK: Plain areas for the boats the station only asks

extension Patrol {
    /// Where they were asked to look, in the words that are said on the radio.
    public enum Area: String, Codable, CaseIterable, Sendable { case shore, breakwater, scene }
    /// Saves from before have only `nearKayak`.
    var where_: Area { area ?? (nearKayak ? .scene : .shore) }
}
extension Game {
    /// The places this crew could be asked to search. SOURCE that they are asked and not ordered: state and local boats are help that the coordinator may use "when
    /// volunteered or available" (SAR Addendum M16130.2D, 4.1.5.2). Harbor One stays near the harbor.
    func areas(_ o: Patrol.Owner) -> [Patrol.Area] {
        if state.kind == .pier { return [] }
        return [.shore] + (o == .sheriff ? [.scene] : []) + (Coast.now.id == .ludington && sceneName != "breakwater" ? [.breakwater] : [])
    }
    private func label(_ a: Patrol.Area, _ o: Patrol.Owner) -> String {
        switch a { case .shore: o == .city ? "Along the beaches by the harbor" : "Close to the beach"; case .breakwater: "Around the breakwaters"; case .scene: "Around the \(sceneName)" }
    }
    private func areaReply(_ a: Patrol.Area, _ o: Patrol.Owner) -> Reply {
        let word = a == .shore ? "Beach" : a == .scene ? "Kayak" : "Pier"
        return Reply(label: label(a, o), line: o.line + word, effect: .story, tag: "area.\(o.rawValue).\(a.rawValue)")
    }
    /// The answers to "Where do you want us?" that came after build 23.
    func moreAreas(_ o: Patrol.Owner) -> [Reply] { areas(o).filter { $0 == .breakwater }.map { areaReply($0, o) } }
    /// Once they have said how it goes, they can be sent somewhere else.
    func askArea(_ o: Patrol.Owner, _ call: Int) {
        guard let p = state[keyPath: o.place] else { return }
        let all = areas(o).filter { $0 != p.where_ }; guard !all.isEmpty else { return }
        takeBack { $0.replies.contains { $0.tag?.hasPrefix("area.\(o.rawValue)") == true } }        // asked again before answering the last one
        ask(call, [Reply(label: "Carry on where they are", line: o.line + "On", effect: .none, tag: "area.\(o.rawValue).on")] + all.map { areaReply($0, o) })
    }
    func areaReply(_ r: Reply) {
        let w = r.tag!.split(separator: "."); say(r.line)
        guard w.count == 3, let o = Int(w[1]).flatMap(Patrol.Owner.init), let a = Patrol.Area(rawValue: String(w[2])), var p = state[keyPath: o.place] else { return }
        p.area = a; p.nearKayak = a == .scene
        // Already out there: they turn for it from where they are.
        if [.transit, .searching].contains(p.phase) {
            let way = patrolWay(a, o, from: p.position); if !way.path.isEmpty { p.path = way.path; p.outbound = way.outbound; p.leg = 0; p.phase = .transit }
        }
        state[keyPath: o.place] = p; later(o.line + "Roger", in: answerTime())
    }
    /// Outside both breakwaters and across the entrance between them.
    func breakwaterPath() -> [Vec] {
        let gap = max(Spotting.sweepWidth(state.weather, state.clock, lifeJacket: 0.5), 150)
        return SearchPlan(kind: .expandingSquare, center: .zero, reference: state.clock, heading: 0, spacing: gap, width: 1400).path.map { Place.harborEntrance + Vec(-150, 0) + $0 }
    }
    func areaWords(_ p: Patrol) -> String {
        switch p.where_ { case .breakwater: "Searching around the breakwaters"; case .scene: "Searching around the \(sceneName)"; case .shore: p.owner == .city ? "Searching near the harbor" : "Searching along the beach" }
    }
}

extension Script {
    /// Text only until they are recorded. The order has the form of 29500's. "Unable" is in the Radiotelephone Handbook, CGTTP 6-01.1B. The rest are GUESSES.
    static let patternLines: [Line] = [
        Line("refuseSectors", .rescue29, "Station, five zero zero, unable. Another boat is on a Victor Sierra there. Request a different pattern. Over."),
        Line("heloPlan", .station, "Rescue six zero five niner, Station Ludington. Your search is {pattern:pattern}, centered on {lat:#} north, {lon:#} west. First leg {heading:#}. Over."),
        Line("heloPlanRoger", .helo, "Station Ludington, Rescue six zero five niner, roger, {pattern:pattern}. We'll be on scene at {time:@}. Over."),
        Line("heloPlanNear", .helo, "Station Ludington, Rescue six zero five niner, roger, {pattern:pattern}. Over."),
        Line("heloPlanDone", .helo, "Station Ludington, Rescue six zero five niner. Search complete, nothing sighted. Starting over the whole area now. Over."),
        Line("heloNoFuel", .helo, "Station Ludington, Rescue six zero five niner, unable. We don't have the fuel to search that far out. Over."),
        Line("patrolPier", .station, "Marine Patrol, Station Ludington, roger. Request you search around the breakwaters. Report any sightings. Over."),
        Line("patrolOn", .station, "Marine Patrol, Station Ludington, roger. Carry on with your search. Out."),
        Line("patrolWay", .patrol, "Station Ludington, Marine Patrol. En route to the search area. Over."),
        Line("harborWay", .harborOne, "Station Ludington, Harbor One. En route to the search area. Over."),
        Line("harborBeach", .station, "Harbor One, Station Ludington, roger. Request you search the beaches near the harbor. Report any sightings. Over."),
        Line("harborPier", .station, "Harbor One, Station Ludington, roger. Request you search around the breakwaters. Report any sightings. Over."),
        Line("harborOn", .station, "Harbor One, Station Ludington, roger. Carry on with your search. Out."),
        Line("harborRoger", .harborOne, "Station Ludington, Harbor One. Wilco. Out."),
    ] + Neighbor.Home.allCases.filter { $0 != .plane }.flatMap { h -> [Line] in
        let id = h.line, who = h.speaker, call = h.call, s = h.opening
        return [
            Line(id + "Plan", .station, "\(call), Station Ludington. Your search is {pattern:pattern}, centered on {lat:#} north, {lon:#} west. First leg {heading:#}. Over."),
            Line(id + "PlanRoger", who, "\(s), roger, {pattern:pattern}. We'll be on scene at {time:@}. Over."),
            Line(id + "PlanNear", who, "\(s), roger, {pattern:pattern}. Over."),
            Line(id + "Shoal", who, "\(s), unable. Part of that search is on land or in water too shallow for us. Request a new plan. Over."),
            Line(id + "TooLong", who, "\(s), unable. We don't have the time or the fuel for that and the run home. Request a shorter search. Over."),
            Line(id + "Sectors", who, "\(s), unable. Another boat is on a Victor Sierra there. Request a different pattern. Over."),
        ]
    }
}
