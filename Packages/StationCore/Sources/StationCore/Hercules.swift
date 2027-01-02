import Foundation

// The long-range search plane, an HC-130J. Heather, January 2, 2027: "Add ice team, air boat, and c-130 to game and card if appropriate", and earlier: "C130 should
// have good search capabilities too". Sources, and which cases it fits, are in docs/SOURCES.md under "The search plane". The choices are in docs/DECISIONS.md.
//
// It runs as the crews from other stations do (`NearbyBoats.swift`), with fuel, hours and a search plan of its own. What differs is here: the player asks for it
// through Sector, it searches by radar or by eye, whichever sees farther now, a radar contact is only an echo until the crew has flown over and looked, and it can't
// pick anybody up. It circles over them and guides the others in.

extension Neighbor {
    /// What only the search plane needs.
    struct Radar: Codable, Equatable, Sendable {
        /// Other vessels and floating things that look the same on the radar as a small boat. Nil until it is near enough to see any.
        var echoes: [Vec]?
        /// What it has turned to, to look at.
        var checking: Check?
        /// The place it circles while it waits for something to do.
        var waits: Vec?
        /// How many echoes turned out to be something else.
        var others = 0
        /// How it said it was searching.
        var saidRadar: Bool?
    }
    struct Check: Codable, Equatable, Sendable {
        var at: Vec
        /// Nil for an echo that is something else. The player can't tell before the crew has looked.
        var target: Target?
        /// When it has had a good look. Nil until it is there.
        var until: Double?
    }
    var isChecking: Bool { phase == .closing && radar?.checking != nil }
}

/// What the plane searches with. The crew chooses, and says why.
struct PlaneLook: Equatable {
    /// Metres. Zero where that one is no use.
    let radar: Double, eye: Double
    var byRadar: Bool { radar > eye }
    var width: Double { max(radar, eye) }
}

enum PlaneSearch {
    /// SOURCE: SAR Addendum M16130.2D, table H-27, sweep widths in nautical miles for the C-130's AN/APS-137 radar, by wind: the 16-mile scale for a life raft, which is the
    /// only one to use for rafts, and the 32-mile scale for boats of 17 to 25 and of 26 to 35 feet. Each step counts at its middle, and straight lines join them.
    /// GUESS: no widths have been published for the APY-11 that today's planes carry, so these stand for it.
    static let winds = [2.5, 7.5, 12.5, 17.5, 22.5, 30, 40, 50, 60]
    static func radarTable(_ k: Target) -> [Double] {
        switch k {
        case .raft: [12.1, 8.6, 3.1, 0, 0, 0, 0, 0, 0]
        case .powerboat: [17.4, 15.7, 12.0, 6.6, 0, 0, 0, 0, 0]
        case .sailboat: [22.1, 21.7, 20.9, 19.7, 18.1, 14.9, 9.3, 2.1, 0]
        // The published tables have nothing for a person, ice or a beach raft, which hardly show.
        default: [0, 0, 0, 0, 0, 0, 0, 0, 0]
        }
    }
    static func radar(_ k: Target, windKnots w: Double) -> Double {
        let v = radarTable(k); guard w > winds[0] else { return v[0] * Unit.nm }
        guard let i = winds.indices.dropLast().first(where: { w <= winds[$0 + 1] }) else { return 0 }
        return (v[i] + (v[i + 1] - v[i]) * (w - winds[i]) / (winds[i + 1] - winds[i])) * Unit.nm
    }
    /// SOURCE: table H-11, fixed wing at 500 feet, by visibility of 1, 3, 5 and 10 miles, and corrected to 180 knots: a life raft for four, a sailboat of 30 feet, a boat of 20 feet.
    static func eyeTable(_ k: Target) -> [Double]? {
        switch k {
        case .person: [0.1, 0.1, 0.1, 0.1]
        case .raft: [0.4, 1.0, 1.3, 1.8]
        case .sailboat: [0.6, 2.3, 3.6, 5.9]
        case .powerboat: [0.5, 1.7, 2.4, 3.6]
        default: nil
        }
    }
    /// By eye in daylight. After dark the best of the camera and the lookouts' goggles. SOURCE for the camera: M3710.1F, B-5, "of limited use as a pure search tool".
    /// GUESS: no goggle widths were found for planes, so half of a helicopter's without its light, for the speed.
    static func eye(_ k: Target, _ w: Weather, _ t: Double) -> Double {
        let heat = NightSearch.heat(k, w, t) * Unit.nm
        if w.isDark(t) { return max(heat, NightSearch.goggles(k, lit: false, lifeJacket: 0.5, w, t) * Unit.nm / 2) }
        let day = Spotting.sweepWidth(w, t, k, lifeJacket: 0.5, table: eyeTable(k))
        return max(w.visibilityNM < 1 ? min(day, 1.4 * w.visibilityNM * Unit.nm) : day, heat)
    }
    static func look(_ k: Target, _ w: Weather, _ t: Double) -> PlaneLook { PlaneLook(radar: radar(k, windKnots: w.windKnots(t)), eye: eye(k, w, t)) }
}

extension Tuning {
    /// SOURCE: Air Station Elizabeth City, where five of these planes are based. About 680 miles from Ludington and 45 from the water off Virginia Beach.
    static var planeHome: Vec { SeaChart.now.position(latitude: 36.2606, longitude: -76.1746) }
    /// SOURCES: 320 knots and 4,900 miles (Air Operations Manual M3710.1F, appendix B), so the tanks last about 15 hours. It searches at 180 to 220 knots (table H-27's notes).
    static let planeKnots = 320.0, planeSearchKnots = 180.0, planeHours = 4900 / planeKnots
    /// GUESS: low down it burns more for every hour than it does up high.
    static let planeLowBurn = 1.3
    /// SOURCE: twelve hours of flying for a crew of a pressurized plane (M3710.1F, table 3-2).
    static let planeCrewHours = 12.0
    /// Knots of wind. GUESS: no limit for a search was found, only that crews stay out of severe turbulence.
    static let planeWindLimit = 60.0
    /// SOURCE: lanes less than a mile apart are hard to fly and call for a helicopter or a boat (Addendum 5.6.3).
    static let planeLane = Unit.nm
    /// Minutes until it takes off. SOURCE for 30 at most: M3710.1F, B-0. GUESS for the rest.
    static let planeReady = 15.0...30.0
    /// How often one is free. GUESSES. Off Virginia it is the local search plane. For Lake Michigan it comes only for a long search, and other places want it too.
    /// SOURCE that it does come: one from Elizabeth City searched Lake Michigan for a missing fisherman in September 2023 (wilx.com).
    static var planeFree: Double { Coast.now.id == .littlecreek ? 0.85 : 0.5 }
    /// Minutes over an echo before the crew can say what it is, and for something already seen by eye. GUESSES.
    static let planeLooks = 2.5...4.0, planeLooksSeen = 1.5
    /// How many other echoes there are, and how far from the plane they begin to show. GUESSES.
    static var planeEchoes: ClosedRange<Double> { Coast.now.id == .littlecreek ? 1...3.99 : 2...4.99 }
    static let planeNear = 30 * Unit.nm
    /// How wide it circles. GUESS: a gentle turn at 180 knots.
    static let planeCircle = 1.2 * Unit.nm
}

extension Game {
    private var plane: Neighbor? { neighbors.first { $0.home == .plane } }
    /// What any crew but the plane's has gone to look at last.
    var lastLook: Contact? { contacts.last { $0.boat != Neighbor.Home.plane.contact } }

    // MARK: Asking for it

    func planeAvailable() -> (allowed: Bool, note: String) {
        guard state.story != nil, isListed(.searchPlane) else { return (false, "Not for this case.") }
        guard needsNeighbors else { return (false, "Nobody is missing any more.") }
        if state.kind == .overdue, story.isLocated { return (false, "The sailboat has been found.") }
        if let n = plane {
            switch n.phase {
            case .noBoat: return (false, "Sector has no search plane free.")
            case .preparing: return (false, "Getting ready.")
            case .returning, .home: return (false, "It has gone home.")
            default: return (false, "It's on the case.")
            }
        }
        if state.queue.contains(where: { $0.tag == "nearby.plane" }) { return (false, "Asked. Waiting for an answer.") }
        return (true, "A plane that searches a wide area by radar. \(Coast.now.id == .ludington ? "It comes from North Carolina, which takes over two hours." : "It can't pick anyone up.")")
    }
    /// Sector finds one, or says that there is none. Its own dice, so asking never changes what else happens in the case.
    func planeAnswer() {
        guard needsNeighbors, plane == nil else { return }
        if state.kind == .overdue, !story.knowsDeparture { say("heloConfirm"); return }
        let t = state.clock, d = r("plane")
        guard !isTooRough(.plane), d.chance(Tuning.planeFree) else {
            var n = Neighbor(.plane, until: t); n.phase = .noBoat; state.neighbors = neighbors + [n]; say("planeNo"); return
        }
        let ready = r("planeReady").uniform(Tuning.planeReady.lowerBound, Tuning.planeReady.upperBound) * 60
        var n = Neighbor(.plane, until: t + ready); n.radar = .init(); state.neighbors = neighbors + [n]
        say("planeYes", ["eta": Self.longEta(ready + Tuning.planeHome.distance(to: datum ?? kayak.position) / (Tuning.planeKnots * Unit.knot))])
    }
    /// Nobody is missing, or somebody else has found the boat it is looking for.
    func planeIsDone(_ n: Neighbor) -> Bool { !needsNeighbors || state.kind == .overdue && story.isLocated && n.sighted == nil }
    /// It says goodbye only if it was over them. Otherwise the others have called it off.
    func planeClears(_ i: Int) { if neighbors[i].sighted != nil { say("planeClear") }; state.neighbors![i].sighted = nil }
    /// An echo that nobody has looked at is no use to anyone once the plane has gone.
    func dropEcho(_ i: Int) { state.neighbors![i].radar?.checking = nil; state.contacts?.removeAll { $0.boat == Neighbor.Home.plane.contact && $0.what == nil } }

    // MARK: What it sees

    func planeLook(at t: Double) -> PlaneLook { PlaneSearch.look(state.sought, state.weather, t) }
    /// Why it searches the way it does, as a number in the list `planeWhy`.
    private func planeWhy(_ l: PlaneLook) -> Int {
        let w = state.weather, t = state.clock
        return l.byRadar ? w.visibilityNM < 3 ? 1 : w.isDark(t) ? 2 : 0 : w.isDark(t) ? 4 : 3
    }
    /// For its page.
    var planeWords: String? {
        guard let n = plane, !isClosed else { return nil }
        if n.sighted != nil { return "Circling over them, to guide the others in." }
        guard [.searching, .standingBy].contains(n.phase) else { return n.isChecking ? "An echo could be anything until the crew has looked." : nil }
        let l = planeLook(at: state.clock)
        return ["By radar, which sees far over this sea.", "By radar, which sees through the fog.", "By radar, which doesn't need daylight.",
                "By eye. In these waves, radar sees less.", "With night goggles and a heat camera. In these waves, radar sees less."][planeWhy(l)]
    }
    /// It has got to its area and starts.
    func planeStarts(_ i: Int) {
        guard let p = neighbors[i].plan else { return }
        let l = planeLook(at: state.clock); state.neighbors![i].radar?.saidRadar = l.byRadar
        say("planeScene", place(frame(p, state.clock)).merging(["pattern": Self.word(p.kind), "why": Script.list("planeWhy")[planeWhy(l)]]) { a, _ in a })
    }
    /// The lookouts and the radar, over what it has flown since the last step.
    func planeLooks(_ i: Int, from was: Vec, run: Double, factor: Double) {
        let t = state.clock, n = neighbors[i], now = n.position
        guard run > 0, n.sighted == nil, n.radar != nil, now.distance(to: kayak.position) < 80 * Unit.nm else { return }
        let l = planeLook(at: t); guard l.width > 0 else { return }
        // The wind has got up or gone down, and the other way is clearly better now.
        if n.phase == .searching, let said = n.radar?.saidRadar, said != l.byRadar, l.width > 1.2 * min(l.radar, l.eye) { state.neighbors![i].radar!.saidRadar = l.byRadar; say("planeSwitch", ["why": Script.list("planeWhy")[planeWhy(l)]]) }
        // It covers half a mile in every step. Where the strip is narrow, the likely area needs more than one point of that.
        let parts = min(max(Int((run / (l.width * factor / Spotting.shape)).rounded(.up)), 1), Self.planeParts)
        for k in 1...parts { state.neighbors![i].sweeps.append(Sweep(time: t, position: was + (now - was) * ((Double(k) - 0.5) / Double(parts)), run: run / Double(parts), width: l.width * factor, target: state.sought)) }
        guard !state.isRescued, state.boat.phase != .investigating else { return }
        func sees(_ p: Vec, _ width: Double) -> Bool { let h = Self.exposure([was, now], width: width * factor, of: [(p, 1)])[0]; return h > 1e-6 && state.random.chance(1 - exp(-h)) }
        for k in lookedFor where k != .rocks {
            let p = place(of: k), own = PlaneSearch.look(k, state.weather, t)
            if sees(p, own.width) { turnsTo(i, p, k, byRadar: own.byRadar); return }
        }
        guard l.byRadar else { return }
        if n.radar!.echoes == nil, let c = datum, let s = likelySize, let axis = likelyAxis, now.distance(to: c) < Tuning.planeNear {
            let chart = SeaChart.now, n = Int(r("planeEchoes").uniform(Tuning.planeEchoes.lowerBound, Tuning.planeEchoes.upperBound))
            // Spread over the likely area and the water just around it.
            let long = max(s.long, 8 * Unit.nm) * 0.7, wide = max(s.wide, 8 * Unit.nm) * 0.7
            state.neighbors![i].radar!.echoes = (0..<n).map { c + Vec.polar(axis, r("planeLong\($0)").uniform(-long, long)) + Vec.polar(axis + 90, r("planeWide\($0)").uniform(-wide, wide)) }.filter { !chart.contains($0) || chart.isWater($0) }
        }
        for (j, e) in (neighbors[i].radar!.echoes ?? []).enumerated() where sees(e, l.radar) { state.neighbors![i].radar!.echoes!.remove(at: j); turnsTo(i, e, nil, byRadar: true); return }
    }
    /// The most points one step of ten seconds is logged as.
    static let planeParts = 6
    /// It leaves its pattern for a look. The call is the same whatever it is, because nobody knows yet.
    private func turnsTo(_ i: Int, _ p: Vec, _ k: Target?, byRadar: Bool) {
        let t = state.clock
        // Where the echo seems to be, before they are over it. GUESS for how far off.
        let seems = p + (byRadar ? Vec(state.random.gaussian(0, 150), state.random.gaussian(0, 150)) : .zero)
        if neighbors[i].phase == .searching, let plan = neighbors[i].plan { state.neighbors![i].offset = neighbors[i].position - frame(plan, t) }
        state.contacts = contacts + [Contact(boat: Neighbor.Home.plane.contact, time: t, position: seems)]
        state.neighbors![i].phase = .closing; state.neighbors![i].route = [p]; state.neighbors![i].radar!.checking = .init(at: p, target: k)
        if !byRadar { state.neighbors![i].radar!.checking!.until = t + neighbors[i].position.distance(to: p) / (Tuning.planeSearchKnots * Unit.knot) + Tuning.planeLooksSeen * 60 }
        say(byRadar ? "planeContact" : "planeSees", place(seems))
    }
    /// One step of going there, and round it until they can say what it is.
    func planeChecks(_ i: Int, _ ran: Double) {
        var n = neighbors[i]; let t = state.clock
        guard let c = n.radar?.checking, c.target.map(lookedFor.contains) ?? true else { dropEcho(i); carriesOn(i); return }
        let p = c.target.map(place(of:)) ?? c.at
        if n.position.distance(to: p) > Tuning.planeCircle + ran { n.route = [p]; _ = n.follow(ran) } else {
            circle(&n, around: p, ran)
            if c.until == nil { n.radar!.checking!.until = t + r("planeLook\(n.radar!.others)").uniform(Tuning.planeLooks.lowerBound, Tuning.planeLooks.upperBound) * 60 }
        }
        state.neighbors![i] = n
        if let u = n.radar!.checking!.until, t >= u { identifies(i, c.target, at: p) }
        // Fuel and hours run on while it looks.
        if neighbors[i].phase == .closing, spare(neighbors[i]) < 0 { say("planeFuel"); sendHome(i) }
    }
    private func identifies(_ i: Int, _ k: Target?, at p: Vec) {
        let t = state.clock, all = Script.list("planeThing"), j = contacts.lastIndex { $0.boat == Neighbor.Home.plane.contact && $0.what == nil }
        let thing = all[(Int(r("planeThing").uniform(0, Double(all.count))) + neighbors[i].radar!.others) % all.count]
        if let j { state.contacts![j].time = t; state.contacts![j].position = p; state.contacts![j].what = k.map(Self.word) ?? thing; state.contacts![j].isPaddler = k != nil }
        state.neighbors![i].radar!.checking = nil
        guard let k else { state.neighbors![i].radar!.others += 1; say("planeNotThem", ["thing": thing]); carriesOn(i); return }
        // It can't land on the water or lift anyone. It stays over them, and everybody else comes.
        state.neighbors![i].phase = .standingBy; state.neighbors![i].until = .greatestFiniteMagnitude; state.neighbors![i].plan = nil; state.neighbors![i].offset = nil; state.neighbors![i].sighted = k
        story.isLocated = true; state.truth.position = p; located(60); story.used.append("planeFound")
        say(k == .sailboat ? "planeOverSail" : "planeOver", place(p))
        if [.standingBy, .transit, .searching].contains(state.boat.phase) {
            state.plan = nil; state.boat.phase = .standingBy; headForKayak(); if state.kind == .overdue { later("divert", in: 25) }
        }
        for j in neighbors.indices where j != i && neighbors[j].isFree { state.neighbors![j].relieves = false; choose(j) }
        tellAircraft(); cachedSuggestionReset()
    }
    /// The helicopter hears the plane on the radio, and searches from the new place.
    private func tellAircraft() {
        guard let a = story.assets.lastIndex(where: { $0.kind == .helicopter }), [.getting, .coming, .searching].contains(story.assets[a].phase), story.brief != nil else { return }
        story.brief = briefing(nil); story.assets[a].plan = nil
    }
    /// Back to the pattern where it left it, or to a new one.
    private func carriesOn(_ i: Int) {
        state.neighbors![i].sighted = nil; state.neighbors![i].route = []; state.neighbors![i].phase = .transit
        guard neighbors[i].plan != nil else { choose(i); return }
        if neighbors[i].offset != nil { state.neighbors![i].hasLookedAgain = true; state.neighbors![i].told = true }
    }
    /// Round and round: over the people it has found, or over the middle of the likely area while it has nothing better to do.
    func circle(_ n: inout Neighbor, _ ran: Double) {
        if let k = n.sighted {
            let p = place(of: k); circle(&n, around: p, ran)
            // While it is overhead the place is known.
            guard story.found == nil, state.clock - (story.known.last?.time ?? 0) >= 300 else { return }
            located(60); if state.boat.phase == .standingBy, state.boat.isStanding != true { headForKayak() }
            tellAircraft(); return
        }
        if n.radar?.waits == nil { n.radar?.waits = datum }
        circle(&n, around: n.radar?.waits ?? kayak.position, ran)
    }
    private func circle(_ n: inout Neighbor, around c: Vec, _ ran: Double) {
        let far = n.position.distance(to: c), r = Tuning.planeCircle; n.speedKnots = Tuning.planeSearchKnots; n.route = []
        if far > r + ran { n.heading = n.position.bearing(to: c); n.position += (c - n.position) * (ran / far); return }
        let from = far > 1 ? c.bearing(to: n.position) : 0, to = from + ran / r * 180 / .pi
        n.position = c + Vec.polar(to, r); n.heading = normalizedDegrees(to + 90)
    }
}

extension Script {
    static let planeLists: [String: [String]] = [
        "planeWhy": ["Searching by radar. The sea is calm enough for a small target to show", "Searching by radar. It sees through this fog and we can't", "Searching by radar. It doesn't need daylight",
                     "Searching by eye. There's too much sea for radar to pick out something that small", "Searching with goggles and the camera. There's too much sea for radar to pick out something that small"],
        "planeThing": ["a fishing boat", "another sailboat", "a motor yacht", "a big floating log"],
    ]
    /// Text only, until they are recorded. SOURCES: "Rescue" and the number on a case, CGTTP 6-01.1A, 3.n.4; the order's form is 29500's. A radar contact, "on scene" and
    /// "unable" are in published use (docs/SOURCES.md). The rest of the wording is a GUESS.
    static let planeLines: [Line] = [
        Line("askPlane", .station, "Sector Lake Michigan, Station Ludington. Request a long-range search plane for this case. Over."),
        Line("planeYes", .sector, "Station Ludington, Sector. Rescue two zero one seven is launching from Air Station Elizabeth City. On scene in about {eta:longEta}. Over."),
        Line("planeNo", .sector, "Station Ludington, Sector. We have no search plane free. Over."),
        Line("planeOut", .searchPlane, "Station Ludington, Rescue two zero one seven. Airborne from Elizabeth City with a crew of seven. We'll be with you at {time:@}. Over."),
        Line("planeScene", .searchPlane, "Station Ludington, Rescue two zero one seven. On scene and starting our search, {pattern:pattern}, centered on {lat:#} north, {lon:#} west. {why:planeWhy}. Over."),
        Line("planeSwitch", .searchPlane, "Station Ludington, Rescue two zero one seven. The sea has changed. {why:planeWhy}. Over."),
        Line("planeNext", .searchPlane, "Station Ludington, Rescue two zero one seven. Area complete, nothing sighted. Starting the next one, {pattern:pattern}. Over."),
        Line("planeDone", .searchPlane, "Station Ludington, Rescue two zero one seven. Area complete, nothing sighted. Circling the area. Over."),
        Line("planeContact", .searchPlane, "Station Ludington, Rescue two zero one seven. Radar contact, {lat:#} north, {lon:#} west. We can't tell what it is yet. Going over for a look. Over."),
        Line("planeSees", .searchPlane, "Station Ludington, Rescue two zero one seven. We have something in sight and we're turning to check it. Over."),
        Line("planeNotThem", .searchPlane, "Station Ludington, Rescue two zero one seven. It's {thing:planeThing}. Continuing our search. Over."),
        Line("planeOver", .searchPlane, "Station Ludington, Rescue two zero one seven. We have the raft in sight, with people in it. Position {lat:#} north, {lon:#} west. We can't pick them up. We'll circle overhead and guide the others in. Over."),
        Line("planeOverSail", .searchPlane, "Station Ludington, Rescue two zero one seven. We have the Windrose in sight, with people on deck. Position {lat:#} north, {lon:#} west. We can't pick them up. We'll circle overhead and guide the others in. Over."),
        Line("planeClear", .searchPlane, "Station Ludington, Rescue two zero one seven. We see them in good hands. Returning to Elizabeth City. Out."),
        Line("planeLow", .searchPlane, "Station Ludington, Rescue two zero one seven. Thirty minutes of search time left, then we return to Elizabeth City. Over."),
        Line("planeHours", .searchPlane, "Station Ludington, Rescue two zero one seven. We're at our crew hours limit, returning to Elizabeth City. Over."),
        Line("planeFuel", .searchPlane, "Station Ludington, Rescue two zero one seven. We're down to our fuel reserve and returning to Elizabeth City. Over."),
        Line("planeRough", .searchPlane, "Station Ludington, Rescue two zero one seven. The wind is past our limits. Returning to Elizabeth City. Over."),
        Line("planePlan", .station, "Rescue two zero one seven, Station Ludington. Your search is {pattern:pattern}, centered on {lat:#} north, {lon:#} west. First leg {heading:#}. Over."),
        Line("planePlanRoger", .searchPlane, "Station Ludington, Rescue two zero one seven, roger, {pattern:pattern}. We'll be on scene at {time:@}. Over."),
        Line("planePlanNear", .searchPlane, "Station Ludington, Rescue two zero one seven, roger, {pattern:pattern}. Over."),
        Line("planeTooLong", .searchPlane, "Station Ludington, Rescue two zero one seven, unable. We don't have the time or the fuel for that and the flight home. Request a shorter search. Over."),
        Line("planeTurns", .searchPlane, "Station Ludington, Rescue two zero one seven, unable. We can't turn tightly enough for a Victor Sierra. Request parallel tracks. Over."),
    ]
}
