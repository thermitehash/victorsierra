import Foundation

// 29500 and the aircraft searching as a team: water of their own, the aircraft leading the boat in, and what the boat does when it finishes first.
// Heather, January 1, 2027, picked "Build the first three together". Sources are in docs/SOURCES.md, "Boats and aircraft together".

/// Water the aircraft leaves to 29500, in its own pattern's frame: x across the lanes, y along them, from the middle of the pattern.
struct Hole: Codable, Equatable, Sendable {
    var low: Vec, high: Vec
    /// Lanes around the hole instead of over it: one side, above it, the other side, below it. `xs` are the lanes, `half` is half their length.
    func lanes(_ xs: [Double], half: Double, spacing: Double) -> [Vec] {
        let low = Vec(self.low.x, max(self.low.y, -half)), high = Vec(self.high.x, min(self.high.y, half))
        guard low.y < high.y else { return [] }
        let left = xs.filter { $0 <= low.x }, over = xs.filter { $0 > low.x && $0 < high.x }, right = xs.filter { $0 >= high.x }
        var pts: [Vec] = []
        // Each lane starts at its nearer end. The first side is begun where it will end at the top.
        func fly(_ lanes: [Double], _ a: Double, _ b: Double) {
            guard b - a > spacing / 2 else { return }
            for x in lanes {
                let p = Vec(x, a), q = Vec(x, b), isUp = pts.last.map { $0.distance(to: p) <= $0.distance(to: q) } ?? (lanes.count % 2 == 1)
                pts += isUp ? [p, q] : [q, p]
            }
        }
        fly(left, -half, half); fly(over, high.y, half); fly(right, -half, half); fly(over.reversed(), -half, low.y)
        return pts
    }
}

extension Story.Brief {
    /// The water 29500 has, as the aircraft was told: a box along the aircraft's lanes, from `center` at the time of the briefing.
    struct Clear: Codable, Equatable { var center: Vec, low: Vec, high: Vec }
}
extension Story {
    /// The aircraft leading 29500 to someone: when it last gave a bearing, how far it was then, and whether the boat's crew has them in sight.
    struct Lead: Codable, Equatable { var time: Double, range: Double? = nil, isSeen = false }
}

extension Tuning {
    // All GUESSES. No manual says how the water is divided between one boat and one aircraft.
    /// The split is suggested when at least this much of the chance lies outside the boat's search, and the boat isn't much later than the aircraft:
    /// otherwise the likeliest water would lie waiting while the faster one flies around it.
    static let splitOutside = 0.2, splitLateness = 15 * 60.0
    /// How well the boat has to cover its part, next to what the aircraft would do there.
    static let splitShare = 0.9
    /// How long after its last call the aircraft gives the next bearing at the soonest, and how near the boat's crew sees them for themselves at most.
    static let leadPause = 45.0, leadSight = 900.0
}

extension Game {
    // MARK: Water of their own

    /// Whether the aircraft could be told to search around 29500.
    public var canSplit: Bool {
        guard isLooking, state.kind?.isClose != true, let a = aircraftOnCase, [.getting, .coming, .searching].contains(a.phase), let s = state.flight else { return false }
        return !s.isLocated && s.guided == nil && s.lift?.goal == nil && s.airPump?.isAwaited != true && s.release?.freed == nil && !lookedFor.isEmpty && datum != nil
    }
    /// The box a search covers, along lanes that run on this heading, from the middle of the search.
    private func box(_ p: SearchPlan, along axis: Double) -> (low: Vec, high: Vec) {
        let q = flown(p).path.map { $0.rotated(clockwise: -axis) }, edge = p.kind == .victorSierra ? 0 : p.spacing / 2
        return (Vec(q.map(\.x).min()! - edge, q.map(\.y).min()! - edge), Vec(q.map(\.x).max()! + edge, q.map(\.y).max()! + edge))
    }
    /// What the aircraft is told about 29500's water. Nil when it isn't to keep out of it.
    func clearance(_ p: SearchPlan?, axis: Double) -> Story.Brief.Clear? {
        guard let p, p.around != nil else { return nil }
        let b = box(p, along: axis); return .init(center: frame(p, state.clock), low: b.low, high: b.high)
    }
    /// The same box where the water has carried it since, seen from the middle of the aircraft's pattern.
    func hole(_ b: Story.Brief, from c: Vec) -> Hole? {
        guard let k = b.clear else { return nil }
        let at = (k.center + Drifter.expectedDrift(b.sought, state.weather, b.time, state.clock, from: k.center) - c).rotated(clockwise: -b.axis)
        return Hole(low: at + k.low, high: at + k.high)
    }
    /// The aircraft's lanes if this plan were sent, for the chart. Empty when it isn't to search around the boat.
    public func aircraftLanes(around p: SearchPlan) -> [Vec] {
        guard p.around != nil, canSplit, let b = briefing(p) else { return [] }
        return heloArea(b, at: b.center).path.map { b.center + $0 }
    }
    /// Seconds until the aircraft is over the search area.
    private func aircraftDue(_ a: Asset) -> Double {
        if a.phase == .searching { return 0 }
        return max(0, a.phase == .getting ? a.until - state.clock : 0) + a.position.distance(to: datum ?? kayak.position) / (Tuning.heloKnots * Unit.knot)
    }
    /// Whether the station would divide the water with the boat on this search, `due` seconds from now.
    func wouldSplit(_ p: SearchPlan, due: Double, sample: [(Vec, Double)], at t: Double) -> Bool {
        guard canSplit, state.flight?.brief?.plan == nil, state.assigned?.contains(where: { $0.to == .aircraft }) != true, let a = aircraftOnCase, due <= aircraftDue(a) + Tuning.splitLateness else { return false }
        let b = box(p, along: p.heading), c = frame(p, t), all = sample.reduce(0) { $0 + $1.1 }
        let inside = sample.filter { (q, _) in let d = (q - c).rotated(clockwise: -p.heading); return d.x >= b.low.x && d.x <= b.high.x && d.y >= b.low.y && d.y <= b.high.y }
        return all > 0 && 1 - inside.reduce(0) { $0 + $1.1 } / all >= Tuning.splitOutside && doesItsShare(p, sample: inside, at: t)
    }
    /// The aircraft only stays out of the likeliest water if 29500 looks it over as well as the aircraft would. A boat's crew often sees a person's head only from
    /// close by, and then the aircraft has to go there too. Without this rule, 300 practice cases of a person overboard had 202 found well, and with it 222. Before the split it was 224.
    private func doesItsShare(_ p: SearchPlan, sample: [(Vec, Double)], at t: Double) -> Bool {
        guard !sample.isEmpty, let b = briefing(nil) else { return false }
        let whole = heloArea(b, at: b.center), f = frame(whole, t)
        let width = Spotting.sweepWidth(state.weather, t, b.sought, lifeJacket: 0.5, air: true)
        func seen(_ h: [Double]) -> Double { zip(sample, h).reduce(0) { $0 + $1.0.1 * (1 - exp(-$1.1)) } }
        let boat = seen(hazards(flown(p).path.map { $0 + frame(p, t) }, sweep: sweepWidth(at: t), sample)), air = seen(hazards(whole.path.map { $0 + f }, sweep: width, sample))
        return boat >= Tuning.splitShare * air
    }
    /// Water that somebody else is about to search: each one's way over the ground at a later time, and how wide they see. 29500's suggestion counts it as if it had
    /// been searched already. Another searcher adds itself to this list.
    func takenWater(at t: Double) -> [(path: [Vec], width: Double)] { [aircraftAhead(at: t)].compactMap { $0 } + neighborWater(at: t) }
    /// What the aircraft still has in front of it. Nil when it isn't about to search for the same thing.
    func aircraftAhead(at t: Double) -> (path: [Vec], width: Double)? {
        guard isLooking, let a = aircraftOnCase, [.getting, .coming, .searching].contains(a.phase), let s = state.flight, !s.isLocated, s.guided == nil, let b = s.brief ?? briefing(), b.sought == state.sought else { return nil }
        let width = Spotting.sweepWidth(state.weather, t, b.sought, lifeJacket: 0.5, air: true)
        if a.phase == .searching, let p = a.plan { let f = frame(p, t); return ([a.position - frame(p, state.clock) + f] + p.path.dropFirst(a.leg).map { f + $0 }, width) }
        guard let p = heloArea() else { return nil }
        let f = frame(p, t); return (p.path.map { f + $0 }, width)
    }

    /// What the station says about the aircraft's part, after its reason for the plan.
    func teamWhy(_ p: SearchPlan) -> String {
        if p.around != nil { return " \(Script.shown("Rescue 6059")) takes the water around it." }
        guard leavesOut else { return "" }
        let t = state.clock, others = (aircraftAhead(at: t) == nil ? [] : [Script.shown("Rescue 6059")]) + neighbors.filter { $0.isFree && $0.plan != nil }.map(\.home.name)
        return others.isEmpty ? "" : " It counts on \(others.joined(separator: " and ")) for the water \(others.count == 1 ? "it is" : "they are") about to search."
    }

    /// The aircraft hears about the split once 29500 has answered, or once it is in the air.
    func splitSoon(_ seconds: Double) {
        guard state.plan?.around != nil, canSplit, aircraftOnCase?.phase != .getting, !state.queue.contains(where: { $0.tag == "splitTell" }) else { return }
        later("splitTell", in: seconds)
    }
    func teamEvent(_ tag: String) {
        switch tag {
        case "splitTell":
            guard let p = state.plan, p.around != nil, canSplit else { return }
            // One conversation at a time.
            if let who = onTheRadio, party(who) != party(.helo) { later(tag, in: 5); return }
            addressing(.helo) { _ = say("splitHelo", place(frame(p, state.clock))) }; expectAnswer(from: .helo); later("splitRoger", in: answerTime())
        case "splitRoger":
            guard state.plan?.around != nil, canSplit, let i = story.assets.lastIndex(where: { $0.kind == .helicopter }) else { return }
            story.brief = briefing(); story.assets[i].plan = nil; say("splitRoger")
        case "nearRoger": if state.boat.isStanding == true { say("nearRoger") }
        default: break
        }
    }

    /// The aircraft has been once around 29500, and takes the whole area on its next pass. SOURCE for going over the same water again for a person in it:
    /// SAR Addendum M16130.2D, 3.4.2(b). That the boat's part is in it from the second pass on is a GUESS: left out for longer, the likeliest water is only
    /// looked at by the slower of the two, and in practice cases fewer people were found alive.
    func wentAround() { guard story.brief?.clear != nil else { return }; story.brief!.clear = nil; say("splitDone") }

    // MARK: The aircraft leads the boat in

    /// 29500 on its way to someone the aircraft holds over: the line for the chart, with the last bearing and range that were called.
    public var lead: (from: Vec, to: Vec, bearing: Double, miles: Double)? {
        guard !isClosed, isBeingLed, let l = state.flight?.lead, l.range != nil, !l.isSeen, let p = state.boat.spot else { return nil }
        let b = shownBoat.position; return (b, p, b.bearing(to: p), b.distance(to: p) / Unit.nm)
    }
    private var isBeingLed: Bool {
        state.boat.phase == .investigating && !state.falseSighting && state.flight?.assets.contains { $0.kind == .helicopter && $0.phase == .working && $0.sighted == state.boat.sighted } == true
    }
    /// One tick of leading. SOURCE: it stays overhead and gives bearings and ranges until the boat has them in sight (SAR Unit Operations CI 16101.13,
    /// 5.3 to 5.3.3). How often, and the words, are GUESSES: a call each time the distance has halved.
    func leadBoat(to p: Vec) {
        guard isBeingLed, var l = story.lead, !l.isSeen else { return }
        let t = state.clock, from = state.boat.position, d = from.distance(to: p)
        guard t >= l.time + Tuning.leadPause else { return }
        if let who = onTheRadio, party(who) != party(.helo), party(who) != party(.rescue29) { return }
        let sight = min(max(sweepWidth(at: t) / 2, 200), Tuning.leadSight)
        if d <= sight { l.isSeen = true; l.time = t; story.lead = l; if l.range != nil { addressing(.helo) { _ = say("leadSeen") } }; return }
        guard l.range.map({ d <= $0 / 2 }) ?? true else { return }
        let isFirst = l.range == nil; l.range = d; l.time = t; story.lead = l
        let bearing = three(from.bearing(to: p)), miles = d / Unit.nm
        if miles < 0.55 { say("leadNear", ["bearing": bearing, "range": Script.list("range")[Self.yards(d).index]]) }
        else { say(isFirst ? "leadFirst" : "leadFar", ["bearing": bearing, "miles": String(format: "%.1f", miles)]) }
    }

    // MARK: 29500 finishes first

    /// The aircraft still has searching to do, or is busy with what it found.
    private var aircraftIsBusy: Bool { aircraftOnCase.map { [.coming, .searching, .working].contains($0.phase) } ?? false }
    /// Waiting because the station said so, while the aircraft works. It is never held against the player.
    var standsByOnOrder: Bool { state.boat.isStanding == true && aircraftIsBusy }

    /// What 29500 could do now that its search is done.
    func askAfterSearch(_ call: Int) {
        let next = Reply(label: "Give them the next search area", line: "standBy", effect: .story, tag: "teamNext")
        guard aircraftIsBusy, isLooking else { ask(call, [Reply(label: "New search plan to follow", line: "standBy", effect: .none)]); return }
        ask(call, [next, Reply(label: "Stand by near Rescue 6059", line: "nearTell", effect: .story, tag: "teamNear"), homeReply]); holdOpen(call)
    }
    private var homeReply: Reply { Reply(label: "Come in for fuel (\(Int((fuelLeft * 100).rounded()))% left)", line: "recall", effect: .story, tag: "teamHome") }
    func teamReply(_ r: Reply) {
        switch r.tag {
        case "teamNear":
            say(r.line); state.boat.isStanding = true; later("nearRoger", in: answerTime())
            // Close to where the aircraft searches, so that it is soon there when something is found.
            if let c = datum, let way = Router.route(from: state.boat.position, to: c) { state.boat.route = way }
        case "teamHome": perform(.recall)
        default: say(r.line)
        }
    }
    /// The question has been settled some other way.
    func takeBackTeam() { takeBack { $0.replies.contains { $0.tag?.hasPrefix("team") == true } } }
    /// One tick of the boat waiting on the station's word. When the aircraft is done, the crew asks again instead of waiting on without a word.
    func moveStanding() {
        guard state.boat.isStanding == true else { return }
        if state.boat.phase != .standingBy { state.boat.isStanding = nil; return }
        guard !aircraftIsBusy, isLooking, state.handover == nil else { return }
        state.boat.isStanding = nil; state.boat.route = []; state.boat.speedKnots = 0
        ask(say("nearDone"), [Reply(label: "Give them the next search area", line: "standBy", effect: .story, tag: "teamNext"), homeReply]); holdOpen(state.messages.last!.id)
    }
}
extension Reply {
    /// The player has just promised a new search plan, so the planner can open.
    public var promisesPlan: Bool { tag == "teamNext" }
}

extension Script {
    /// SOURCE for the form of these calls: the Radiotelephone Handbook, CGTTP 6-01.1B. "Bearing" and "range" are what the manual says an aircraft gives
    /// a boat. The sentences are GUESSES: no published example was found.
    static let teamLines: [Line] = [
        Line("splitHelo", .station, "Rescue six zero five niner, Station Ludington. Our boat has the middle of the area, centered on {lat:#} north, {lon:#} west. Search the water around it. Over."),
        Line("splitRoger", .helo, "Station Ludington, Rescue six zero five niner, roger. We'll search around your boat. Over."),
        Line("splitDone", .helo, "Station Ludington, Rescue six zero five niner. We've been around your boat once, nothing sighted. Starting over the whole area now. Over."),
        Line("leadFirst", .helo, "Five zero zero, Rescue six zero five niner. We're overhead and will guide you in. From you, bearing {bearing:#}, range {miles:#} miles. Over."),
        Line("leadFar", .helo, "Five zero zero, Rescue six zero five niner. Bearing {bearing:#}, range {miles:#} miles. Over."),
        Line("leadNear", .helo, "Five zero zero, Rescue six zero five niner. Bearing {bearing:#}, range {range:range} yards. Over."),
        Line("leadSeen", .rescue29, "Rescue six zero five niner, five zero zero. We have them in sight. Over."),
        Line("nearTell", .station, "Five zero zero, Station Ludington. Rescue six zero five niner is still searching. Stand by near them. Over."),
        Line("nearRoger", .rescue29, "Station, five zero zero, roger. Standing by near the aircraft. Over."),
        Line("nearDone", .rescue29, "Station, five zero zero. Rescue six zero five niner has left the search area. Ready for a new search plan. Over."),
    ]
}
